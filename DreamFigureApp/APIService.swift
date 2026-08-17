import Foundation
import Security

protocol APIServiceProtocol {
    func send(
        messages: [ChatMessage],
        provider: APIProvider,
        model: String,
        apiKey: String
    ) async throws -> String
}

enum APIServiceError: Error, LocalizedError, Equatable {
    case missingAPIKey(provider: APIProvider)
    case invalidModel
    case emptyConversation
    case requestTooLarge
    case disallowedEndpoint
    case unauthorized(provider: APIProvider)
    case rateLimited(retryAfter: Int?)
    case providerUnavailable(provider: APIProvider)
    case rejected(statusCode: Int, message: String?)
    case invalidResponse
    case emptyResponse
    case responseTooLarge
    case timedOut
    case offline
    case secureConnectionFailed
    case networkFailure

    var errorDescription: String? {
        switch self {
        case .missingAPIKey(let provider):
            return "Voeg eerst een API-sleutel voor \(provider.displayName) toe."
        case .invalidModel:
            return "De gekozen modelnaam is ongeldig. Controleer de instellingen."
        case .emptyConversation:
            return "Er is nog geen bericht om te versturen."
        case .requestTooLarge:
            return "Dit gesprek is te groot om veilig te versturen. Wis een deel van de chat en probeer opnieuw."
        case .disallowedEndpoint:
            return "De API-bestemming is niet toegestaan."
        case .unauthorized(let provider):
            return "\(provider.displayName) accepteerde de API-sleutel niet. Controleer of de sleutel nog geldig is."
        case .rateLimited(let retryAfter):
            if let retryAfter, retryAfter > 0 {
                return "De API krijgt nu te veel verzoeken. Probeer het over ongeveer \(retryAfter) seconden opnieuw."
            }
            return "De API krijgt nu te veel verzoeken. Wacht even en probeer opnieuw."
        case .providerUnavailable(let provider):
            return "\(provider.displayName) is tijdelijk niet bereikbaar. Probeer het later opnieuw."
        case .rejected(_, let message):
            if let message, !message.isEmpty {
                return "De API kon dit verzoek niet uitvoeren: \(message)"
            }
            return "De API kon dit verzoek niet uitvoeren. Controleer model en instellingen."
        case .invalidResponse:
            return "De API stuurde een antwoord dat de app niet kon lezen."
        case .emptyResponse:
            return "Het droomfiguur bleef stil. Probeer je bericht nog eens te versturen."
        case .responseTooLarge:
            return "Het antwoord van de API was onverwacht groot en is daarom niet verwerkt."
        case .timedOut:
            return "De API deed er te lang over. Controleer je verbinding en probeer opnieuw."
        case .offline:
            return "Er lijkt geen internetverbinding te zijn."
        case .secureConnectionFailed:
            return "Er kon geen veilige verbinding met de API worden gemaakt."
        case .networkFailure:
            return "De API kon niet worden bereikt. Controleer je verbinding en probeer opnieuw."
        }
    }
}

struct APIService: APIServiceProtocol {
    private let session: URLSession
    private let timeout: TimeInterval

    private static let maximumRequestBytes = 1_500_000
    private static let maximumResponseBytes = 2_000_000
    private static let allowedEndpointStrings: Set<String> = [
        "https://api.x.ai/v1/chat/completions",
        "https://api.deepseek.com/chat/completions"
    ]

    init(session: URLSession = .shared, timeout: TimeInterval = 75) {
        self.session = session
        self.timeout = max(5, timeout)
    }

    func send(
        messages: [ChatMessage],
        provider: APIProvider,
        model: String,
        apiKey: String
    ) async throws -> String {
        try Task.checkCancellation()

        let cleanKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else {
            throw APIServiceError.missingAPIKey(provider: provider)
        }

        let cleanModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.isValidModelName(cleanModel) else {
            throw APIServiceError.invalidModel
        }

        let usableMessages = messages.filter {
            !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        guard !usableMessages.isEmpty else {
            throw APIServiceError.emptyConversation
        }

        let endpoint = provider.endpoint
        guard Self.isAllowed(endpoint) else {
            throw APIServiceError.disallowedEndpoint
        }

        let body = ChatCompletionRequest(
            model: cleanModel,
            messages: usableMessages.map {
                RequestMessage(role: $0.role.rawValue, content: $0.content)
            },
            stream: false
        )
        let encodedBody: Data
        do {
            encodedBody = try JSONEncoder().encode(body)
        } catch {
            throw APIServiceError.invalidResponse
        }
        guard encodedBody.count <= Self.maximumRequestBytes else {
            throw APIServiceError.requestTooLarge
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.httpBody = encodedBody
        request.setValue("Bearer \(cleanKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            try Task.checkCancellation()

            guard data.count <= Self.maximumResponseBytes else {
                throw APIServiceError.responseTooLarge
            }
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIServiceError.invalidResponse
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                throw Self.httpError(
                    statusCode: httpResponse.statusCode,
                    data: data,
                    response: httpResponse,
                    provider: provider,
                    apiKey: cleanKey
                )
            }

            let completion: ChatCompletionResponse
            do {
                completion = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)
            } catch {
                throw APIServiceError.invalidResponse
            }

            guard let content = completion.choices.first?.resolvedContent?
                .trimmingCharacters(in: .whitespacesAndNewlines),
                  !content.isEmpty
            else {
                throw APIServiceError.emptyResponse
            }

            return content
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as APIServiceError {
            throw error
        } catch let error as URLError {
            switch error.code {
            case .cancelled:
                throw CancellationError()
            case .timedOut:
                throw APIServiceError.timedOut
            case .notConnectedToInternet, .networkConnectionLost:
                throw APIServiceError.offline
            case .secureConnectionFailed, .serverCertificateHasBadDate,
                    .serverCertificateUntrusted, .serverCertificateHasUnknownRoot,
                    .serverCertificateNotYetValid, .clientCertificateRejected,
                    .clientCertificateRequired:
                throw APIServiceError.secureConnectionFailed
            default:
                throw APIServiceError.networkFailure
            }
        } catch {
            throw APIServiceError.networkFailure
        }
    }

    private static func isValidModelName(_ model: String) -> Bool {
        guard !model.isEmpty, model.count <= 200 else { return false }
        let forbiddenCharacters = CharacterSet.whitespacesAndNewlines
            .union(.controlCharacters)
        return model.rangeOfCharacter(from: forbiddenCharacters) == nil
    }

    private static func isAllowed(_ endpoint: URL) -> Bool {
        guard endpoint.scheme?.lowercased() == "https",
              endpoint.user == nil,
              endpoint.password == nil,
              endpoint.query == nil,
              endpoint.fragment == nil
        else { return false }

        return allowedEndpointStrings.contains(endpoint.absoluteString)
    }

    private static func httpError(
        statusCode: Int,
        data: Data,
        response: HTTPURLResponse,
        provider: APIProvider,
        apiKey: String
    ) -> APIServiceError {
        switch statusCode {
        case 401, 403:
            return .unauthorized(provider: provider)
        case 408, 504:
            return .timedOut
        case 429:
            let retryAfter = response.value(forHTTPHeaderField: "Retry-After")
                .flatMap(Int.init)
            return .rateLimited(retryAfter: retryAfter)
        case 500...599:
            return .providerUnavailable(provider: provider)
        default:
            return .rejected(
                statusCode: statusCode,
                message: providerMessage(from: data, redacting: apiKey)
            )
        }
    }

    private static func providerMessage(from data: Data, redacting apiKey: String) -> String? {
        guard !data.isEmpty,
              let object = try? JSONSerialization.jsonObject(with: data),
              let dictionary = object as? [String: Any]
        else { return nil }

        let rawMessage: String?
        if let error = dictionary["error"] as? [String: Any] {
            rawMessage = error["message"] as? String
        } else if let error = dictionary["error"] as? String {
            rawMessage = error
        } else {
            rawMessage = dictionary["message"] as? String
        }

        guard let rawMessage else { return nil }
        let singleLine = rawMessage
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: apiKey, with: "••••")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !singleLine.isEmpty else { return nil }
        return String(singleLine.prefix(280))
    }
}

private struct ChatCompletionRequest: Encodable {
    let model: String
    let messages: [RequestMessage]
    let stream: Bool
}

private struct RequestMessage: Encodable {
    let role: String
    let content: String
}

private struct ChatCompletionResponse: Decodable {
    let choices: [Choice]

    struct Choice: Decodable {
        let message: ResponseMessage?
        let text: String?

        var resolvedContent: String? {
            message?.content.text ?? text
        }

        private enum CodingKeys: String, CodingKey {
            case message
            case text
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            message = try? container.decodeIfPresent(ResponseMessage.self, forKey: .message)
            text = try? container.decodeIfPresent(String.self, forKey: .text)
        }
    }

    struct ResponseMessage: Decodable {
        let content: ResponseContent

        private enum CodingKeys: String, CodingKey {
            case content
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            content = (try? container.decode(ResponseContent.self, forKey: .content))
                ?? ResponseContent(text: nil)
        }
    }
}

private struct ResponseContent: Decodable {
    let text: String?

    init(text: String?) {
        self.text = text
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            text = nil
        } else if let string = try? container.decode(String.self) {
            text = string
        } else if let parts = try? container.decode([ContentPart].self) {
            let joined = parts.compactMap(\.text).joined()
            text = joined.isEmpty ? nil : joined
        } else {
            text = nil
        }
    }

    private struct ContentPart: Decodable {
        let text: String?
    }
}

enum KeychainStoreError: Error, LocalizedError, Equatable {
    case encodingFailed
    case invalidStoredData
    case keychainLocked
    case accessDenied
    case unexpectedStatus(OSStatus)

    var errorDescription: String? {
        switch self {
        case .encodingFailed:
            return "De API-sleutel kon niet worden gecodeerd."
        case .invalidStoredData:
            return "De bewaarde API-sleutel kon niet worden gelezen."
        case .keychainLocked:
            return "De macOS-sleutelhanger is vergrendeld. Ontgrendel hem en probeer opnieuw."
        case .accessDenied:
            return "macOS gaf geen toegang tot de sleutelhanger."
        case .unexpectedStatus(let status):
            if let message = SecCopyErrorMessageString(status, nil) as String? {
                return "De sleutelhanger gaf een fout: \(message)"
            }
            return "De sleutelhanger gaf een onbekende fout (\(status))."
        }
    }
}

enum KeychainStore {
    private static let service = "com.pwintri.dreamfigure.api-keys"

    static func apiKey(for provider: APIProvider) throws -> String? {
        var query = baseQuery(for: provider)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        switch status {
        case errSecSuccess:
            guard let data = result as? Data,
                  let key = String(data: data, encoding: .utf8)
            else { throw KeychainStoreError.invalidStoredData }
            return key
        case errSecItemNotFound:
            return nil
        default:
            throw mappedError(for: status)
        }
    }

    static func setAPIKey(_ apiKey: String, for provider: APIProvider) throws {
        let cleanKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else {
            try deleteAPIKey(for: provider)
            return
        }
        guard let data = cleanKey.data(using: .utf8) else {
            throw KeychainStoreError.encodingFailed
        }

        let query = baseQuery(for: provider)
        let update = [kSecValueData as String: data]
        let updateStatus = SecItemUpdate(query as CFDictionary, update as CFDictionary)

        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else {
            throw mappedError(for: updateStatus)
        }

        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let addStatus = SecItemAdd(item as CFDictionary, nil)

        if addStatus == errSecDuplicateItem {
            let retryStatus = SecItemUpdate(query as CFDictionary, update as CFDictionary)
            guard retryStatus == errSecSuccess else {
                throw mappedError(for: retryStatus)
            }
        } else if addStatus != errSecSuccess {
            throw mappedError(for: addStatus)
        }
    }

    static func deleteAPIKey(for provider: APIProvider) throws {
        let status = SecItemDelete(baseQuery(for: provider) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw mappedError(for: status)
        }
    }

    private static func baseQuery(for provider: APIProvider) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: provider.rawValue
        ]
    }

    private static func mappedError(for status: OSStatus) -> KeychainStoreError {
        switch status {
        case errSecInteractionNotAllowed:
            return .keychainLocked
        case errSecAuthFailed, errSecUserCanceled:
            return .accessDenied
        default:
            return .unexpectedStatus(status)
        }
    }
}
