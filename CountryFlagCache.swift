//
//  MGCountryFlagCache.swift
//  Mango
//
//  Caches country name and flag emoji by IP using MGCountryCodeUtility.
//

import Foundation
import SwiftUI

@MainActor
final class MGCountryFlagCache: ObservableObject {
    static let shared = MGCountryFlagCache()

    @Published private(set) var cache: [String: (country: String, flag: String)] = [:]
    private var fetchingIPs: Set<String> = []

    func countryAndFlag(for ip: String) -> (country: String, flag: String)? {
        cache[ip]
    }

    func preload(nodes: [FirebaseNode]) {
        for node in nodes {
            guard !node.ip.isEmpty,
                  let country = node.country, !country.isEmpty,
                  let code = node.countryCode, !code.isEmpty,
                  !cache.keys.contains(node.ip) else { continue }
            let flag = code.unicodeScalars
                .compactMap { UnicodeScalar(127397 + $0.value).map { String($0) } }
                .joined()
            var newCache = cache
            newCache[node.ip] = (country, flag.isEmpty ? "🌐" : flag)
            cache = newCache
        }
    }

    func fetchIfNeeded(ip: String) {
        guard !ip.isEmpty,
              !cache.keys.contains(ip),
              !fetchingIPs.contains(ip) else { return }
        fetchingIPs.insert(ip)
        getCountry(for: ip) { [weak self] result in
            Task { @MainActor in
                guard let self else { return }
                self.fetchingIPs.remove(ip)
                if let (country, flag) = result {
                    var newCache = self.cache
                    newCache[ip] = (country, flag)
                    self.cache = newCache
                }
            }
        }
    }
}


/*
 Usage:
 foreach country {
    CountryObject
     .task(id: configuration.id) {
         if let ip = getIp(configuration) {
             countryCache.fetchIfNeeded(ip: ip)
         }
     }
 }
 */
