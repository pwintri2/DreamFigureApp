import Foundation

struct GrokResponse: Codable {
    let choices: [GrokChoice]
}

struct GrokChoice: Codable {
    let message: GrokMessage
}

struct GrokMessage: Codable {
    let role: String
    let content: String
}

struct GrokRequest: Codable {
    let messages: [GrokRequestMessage]
    let model: String
}

struct GrokRequestMessage: Codable {
    let role: String
    let content: String
}

struct DeepSeekResponse: Codable {
    let choices: [DeepSeekChoice]
}

struct DeepSeekChoice: Codable {
    let message: DeepSeekMessage
}

struct DeepSeekMessage: Codable {
    let content: String
}

struct DeepSeekRequest: Codable {
    let messages: [DeepSeekRequestMessage]
    let model: String
}

struct DeepSeekRequestMessage: Codable {
    let role: String
    let content: String
}

class APIService {
    static let shared = APIService()
    
    private let grokBaseURL = "https://api.grok.com/v1/chat/completions"
    private let deepSeekBaseURL = "https://api.deepseek.com/chat/completions"
    
    private init() {}
    
    func sendToGrok(apiKey: String, messages: [ChatMessage], completion: @escaping (Result<String, Error>) -> Void) {
        guard !apiKey.isEmpty else {
            completion(.failure(APIError.missingAPIKey))
            return
        }
        
        let grokMessages = messages.map { message in
            GrokRequestMessage(role: message.role.rawValue, content: message.content)
        }
        
        let requestBody = GrokRequest(
            messages: grokMessages,
            model: "llama-3.1-70b-versatile"
        )
        
        guard let url = URL(string: grokBaseURL) else {
            completion(.failure(APIError.invalidURL))
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        do {
            request.httpBody = try JSONEncoder().encode(requestBody)
        } catch {
            completion(.failure(error))
            return
        }
        
        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let httpResponse = response as? HTTPURLResponse else {
                completion(.failure(APIError.invalidResponse))
                return
            }
            
            guard (200...299).contains(httpResponse.statusCode) else {
                completion(.failure(APIError.httpError(statusCode: httpResponse.statusCode)))
                return
            }
            
            guard let data = data else {
                completion(.failure(APIError.noData))
                return
            }
            
            do {
                let response = try JSONDecoder().decode(GrokResponse.self, from: data)
                if let firstChoice = response.choices.first {
                    completion(.success(firstChoice.message.content))
                } else {
                    completion(.failure(APIError.noContent))
                }
            } catch {
                completion(.failure(error))
            }
        }
        
        task.resume()
    }
    
    func sendToDeepSeek(apiKey: String, messages: [ChatMessage], completion: @escaping (Result<String, Error>) -> Void) {
        guard !apiKey.isEmpty else {
            completion(.failure(APIError.missingAPIKey))
            return
        }
        
        let deepSeekMessages = messages.map { message in
            DeepSeekRequestMessage(role: message.role.rawValue, content: message.content)
        }
        
        let requestBody = DeepSeekRequest(
            messages: deepSeekMessages,
            model: "deepseek-chat"
        )
        
        guard let url = URL(string: deepSeekBaseURL) else {
            completion(.failure(APIError.invalidURL))
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        do {
            request.httpBody = try JSONEncoder().encode(requestBody)
        } catch {
            completion(.failure(error))
            return
        }
        
        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let httpResponse = response as? HTTPURLResponse else {
                completion(.failure(APIError.invalidResponse))
                return
            }
            
            guard (200...299).contains(httpResponse.statusCode) else {
                completion(.failure(APIError.httpError(statusCode: httpResponse.statusCode)))
                return
            }
            
            guard let data = data else {
                completion(.failure(APIError.noData))
                return
            }
            
            do {
                let response = try JSONDecoder().decode(DeepSeekResponse.self, from: data)
                if let firstChoice = response.choices.first {
                    completion(.success(firstChoice.message.content))
                } else {
                    completion(.failure(APIError.noContent))
                }
            } catch {
                completion(.failure(error))
            }
        }
        
        task.resume()
    }
    
    func sendMessage(apiConfig: APIConfig, messages: [ChatMessage], completion: @escaping (Result<String, Error>) -> Void) {
        if apiConfig.preferredModel == "grok" && !apiConfig.grokAPIKey.isEmpty {
            sendToGrok(apiKey: apiConfig.grokAPIKey, messages: messages, completion: completion)
        } else if !apiConfig.deepSeekAPIKey.isEmpty {
            sendToDeepSeek(apiKey: apiConfig.deepSeekAPIKey, messages: messages, completion: completion)
        } else if !apiConfig.grokAPIKey.isEmpty {
            sendToGrok(apiKey: apiConfig.grokAPIKey, messages: messages, completion: completion)
        } else {
            completion(.failure(APIError.noAPIKeyConfigured))
        }
    }
}

enum APIError: Error {
    case missingAPIKey
    case invalidURL
    case invalidResponse
    case httpError(statusCode: Int)
    case noData
    case noContent
    case noAPIKeyConfigured
    
    var localizedDescription: String {
        switch self {
        case .missingAPIKey:
            return "API key is missing"
        case .invalidURL:
            return "Invalid URL"
        case .invalidResponse:
            return "Invalid response from server"
        case .httpError(let statusCode):
            return "HTTP error: \(statusCode)"
        case .noData:
            return "No data received"
        case .noContent:
            return "No content in response"
        case .noAPIKeyConfigured:
            return "No API key configured. Please add Grok or DeepSeek API key."
        }
    }
}
