//
//  UnixUtility.swift
//  TukTuk
//
//  Created by Begench Yangibayev on 13.03.2026.
//

import Foundation
import SwiftUI


struct DateUtility {
    static func formattedDate(_ unix: Int, formatType: DateFormats) -> (state: DateStates, text: String) {
        // Convert unix timestamp (seconds since 1970) to Date
        if (unix == -1) {
            return (state: DateStates.normalDate, text: "")
        }
        let targetDate = Date(timeIntervalSince1970: TimeInterval(unix))
        let now = Date()  // current date/time
        
        // ── 1. Get calendar day difference ─────────────────────────────────
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: now)
        let startOfTarget = calendar.startOfDay(for: targetDate)
        
        let daysDifference = calendar.dateComponents([.day], from: startOfToday, to: startOfTarget).day ?? 0
        
        // ── 2. Decide state & prepare values ────────────────────────────────
        let timeString = convertUnixToFormattedDate(unix, formatType: .hm)  // e.g. "14:35"
        let fullDateString = convertUnixToFormattedDate(unix, formatType: formatType)
        
        var state: DateStates = .normalDate
        var days: Int = 0
        var displayText: String = "Expires at: \(fullDateString)"
        
        if daysDifference == 0 {
            // Same calendar day → "today at HH:mm"
            state = .today
            displayText = "Expires today at \(timeString)"
            
        } else if daysDifference > 0 && daysDifference < 8 {
            // Future date
            state = .daysLeft
            days = daysDifference
            displayText = days == 1 ? "1 day left to expire" : "\(days) days left to expire"
            
        } else if daysDifference < 0{
            // Past date
            state = .daysAgo
            days = abs(daysDifference)
            
            if days == 0 {
                displayText = "Expired today"
            } else if days == 1 {
                displayText = "Expired yesterday"
            } else {
                displayText = "Expired \(days) days ago"
            }
        }
        
        // ── 3. Return final string ──────────────────────────────────────────
        return (state: state, text: displayText)
    }
    
    static private func convertUnixToFormattedDate(_ unix: Int, formatType: DateFormats) -> String {
        
        let unixTimestamp: TimeInterval = Double(unix)
        
        
        // 2. Create a Date object from the TimeInterval (which is in seconds)
        let date = Date(timeIntervalSince1970: unixTimestamp)
        
        // 3. Create and configure a DateFormatter
        let dateFormatter = DateFormatter()
        
        // Set the time zone to the user's local time zone, or a specific one
        dateFormatter.timeZone = TimeZone.current // Use the device's local time zone
        // Or set a specific time zone, e.g., GMT:
        // dateFormatter.timeZone = TimeZone(abbreviation: "GMT")
        
        // Set the locale to ensure correct date/time format based on the user's region
        dateFormatter.locale = Locale.current
        
        // 4. Specify the desired format
        // You can use standard styles:
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .short
        // This will produce a locale-specific format like "Jan 11, 2022 at 7:35 AM"
        
        // Or use a custom date format string:
        dateFormatter.dateFormat = formatType.rawValue
        
        // 5. Convert the Date object to a formatted string
        let formattedDateString = dateFormatter.string(from: date)

        return formattedDateString
        
    }
}



enum DateFormats: String, CaseIterable {
    // Basic date + time (your original – fixed the duplicate)
    case ymdhms       = "yyyy-MM-dd HH:mm:ss"          // 2026-03-13 14:35:22
    case ymdhmsz      = "yyyy-MM-dd HH:mm:ssZ"         // 2026-03-13 14:35:22+0100
    case ymdhms_iso   = "yyyy-MM-dd'T'HH:mm:ss"        // 2026-03-13T14:35:22 (common in APIs)
    case ymdhmsz_iso  = "yyyy-MM-dd'T'HH:mm:ssZ"       // 2026-03-13T14:35:22+0000 (RFC 3339-ish)
    case ymdhms_offset = "yyyy-MM-dd'T'HH:mm:ssZZZZZ"  // 2026-03-13T14:35:22+00:00 (full RFC 3339 style)

    // Date only – very common
    case ymd          = "yyyy-MM-dd"                   // 2026-03-13 (ISO / sortable / filenames)
    case dmy          = "dd-MM-yyyy"                   // 13-03-2026 (many European countries)
    case mdy          = "MM-dd-yyyy"                   // 03-13-2026 (US style)
    case ymd_slash    = "yyyy/MM/dd"                   // 2026/03/13
    case dmy_dot      = "dd.MM.yyyy"                   // 13.03.2026 (Germany, etc.)
    case dmy_slash    = "dd/MM/yyyy"                   // 13/03/2026 (UK, etc.)

    // Date with abbreviated / full month name
    case mmm_d_yyyy   = "MMM d, yyyy"                  // Mar 13, 2026
    case mmmm_d_yyyy  = "MMMM d, yyyy"                 // March 13, 2026
    case eee_mmm_d    = "EEE, MMM d"                   // Fri, Mar 13
    case eeee_mmmm_d_yyyy = "EEEE, MMMM d, yyyy"       // Friday, March 13, 2026

    // Time only
    case hm           = "HH:mm"                        // 14:35 (24-hour)
    case hma          = "h:mm a"                       // 2:35 PM (12-hour)
    case hms          = "HH:mm:ss"                     // 14:35:22
    case hmsa         = "h:mm:ss a"                    // 2:35:22 PM

    // Date + short time
    case ymd_hm       = "yyyy-MM-dd HH:mm"             // 2026-03-13 14:35
    case mdy_hma      = "MM/dd/yyyy h:mm a"            // 03/13/2026 2:35 PM (very common US)
    case dmy_hm       = "dd/MM/yyyy HH:mm"             // 13/03/2026 14:35 (common EU/UK)

    // Other frequently used formats
    case timestamp    = "yyyyMMddHHmmss"               // 20260313143522 (compact / sortable)
    case rfc1123_like = "EEE, dd MMM yyyy HH:mm:ss Z"  // Fri, 13 Mar 2026 14:35:22 +0100
    case short_date   = "MM/dd/yy"                     // 03/13/26
    case short_month  = "MMM yy"                       // Mar 26
    case mmmm_dd      = "MMMM dd"                      // March 12
}


enum DateStates: CaseIterable {
    case daysAgo
    case daysLeft
    case today
    case normalDate
    
    var displayColor: Color? {
        switch self {
        case .daysAgo: return .red
        case .today: return .orange
        default: return nil
        }
    }
}
