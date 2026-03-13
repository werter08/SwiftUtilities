//
//  MGCountryCodeUtility.swift
//  Mango
//
//  Uses ipapi.co (primary) and ipwho.is (fallback) for IP → country/flag lookup.
//  Resolves hostnames to IP first.
//

import Foundation

private struct IPWhoIsResponse: Codable {
    let success: Bool?
    let country: String?
    let country_code: String?
    let flag: FlagInfo?
}

private struct FlagInfo: Codable {
    let emoji: String?
}

private struct IPApiCoResponse: Codable {
    let country_name: String?
    let country_code: String?
}

/// Resolves hostname to first IPv4 address. Returns input if it's already a valid IP.
private func resolveToIP(_ address: String) -> String? {
    let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    let ipv4Pattern = "^([0-9]{1,3}\\.){3}[0-9]{1,3}$"
    if trimmed.range(of: ipv4Pattern, options: .regularExpression) != nil {
        return trimmed
    }
    var hints = addrinfo()
    hints.ai_family = AF_INET
    hints.ai_socktype = SOCK_STREAM
    hints.ai_flags = AI_DEFAULT
    var res: UnsafeMutablePointer<addrinfo>?
    defer { res.map { freeaddrinfo($0) } }
    guard getaddrinfo(trimmed, nil, &hints, &res) == 0,
          let info = res else { return nil }
    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
    guard getnameinfo(info.pointee.ai_addr, info.pointee.ai_addrlen,
                     &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0 else {
        return nil
    }
    return String(cString: hostname)
}

private func countryCodeToFlag(_ code: String) -> String {
    let built = code.unicodeScalars
        .compactMap { UnicodeScalar(127397 + $0.value).map { String($0) } }
        .joined()
    return built.isEmpty ? "🌐" : built
}

func getCountry(for address: String, completion: @escaping ((String, String)?) -> Void) {
    let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
        completion(nil)
        return
    }
    DispatchQueue.global(qos: .userInitiated).async {
        guard let ip = resolveToIP(trimmed) else {
            DispatchQueue.main.async { completion(nil) }
            return
        }
        // Skip private/local IPs – geo APIs won't have them
        if ip.hasPrefix("127.") || ip.hasPrefix("10.") || ip.hasPrefix("192.168.") || ip.hasPrefix("172.") {
            DispatchQueue.main.async { completion(nil) }
            return
        }

        func finish(country: String, code: String) {
            let flag = countryCodeToFlag(code)
            DispatchQueue.main.async { completion((country, flag)) }
        }

        // Try ipapi.co first (reliable, HTTPS, no key)
        if let encoded = ip.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
           let url = URL(string: "https://ipapi.co/\(encoded)/json/") {
            var req = URLRequest(url: url)
            req.httpMethod = "GET"
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.timeoutInterval = 8

            URLSession.shared.dataTask(with: req) { data, _, _ in
                if let data = data,
                   let r = try? JSONDecoder().decode(IPApiCoResponse.self, from: data),
                   let country = r.country_name, !country.isEmpty,
                   let code = r.country_code, !code.isEmpty {
                    finish(country: country, code: code)
                    return
                }
                // Fallback: ipwho.is
                if let enc = ip.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
                   let u = URL(string: "https://ipwho.is/\(enc)") {
                    var r2 = URLRequest(url: u)
                    r2.httpMethod = "GET"
                    r2.setValue("application/json", forHTTPHeaderField: "Accept")
                    r2.timeoutInterval = 8
                    URLSession.shared.dataTask(with: r2) { d, _, _ in
                        if let d = d,
                           let r = try? JSONDecoder().decode(IPWhoIsResponse.self, from: d),
                           r.success != false,
                           let country = r.country, !country.isEmpty {
                            let code = r.country_code ?? "XX"
                            finish(country: country, code: code)
                        } else {
                            DispatchQueue.main.async { completion(nil) }
                        }
                    }.resume()
                } else {
                    DispatchQueue.main.async { completion(nil) }
                }
            }.resume()
        } else {
            DispatchQueue.main.async { completion(nil) }
        }
    }
}
