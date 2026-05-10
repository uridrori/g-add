import Foundation

enum LLMParserError: LocalizedError {
    case missingAPIKey
    case http(Int, String)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey: return "Anthropic API key not set. Add it in Settings."
        case .http(let code, let body): return "Anthropic API error \(code): \(body)"
        case .decoding(let why): return "Could not decode model response: \(why)"
        }
    }
}

struct LLMParser {
    private let model = "claude-haiku-4-5"
    private let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!

    func parse(_ raw: String, now: Date = Date()) async throws -> ParsedEvent {
        guard let apiKey = KeychainHelper.getAPIKey(), !apiKey.isEmpty else {
            throw LLMParserError.missingAPIKey
        }

        let tz = TimeZone.current
        let isoNow = ISO8601DateFormatter.withFractionalSeconds.string(from: now)
        let systemText = """
        You are an event parser. Extract a single calendar event from the user's text.

        Rules:
        - Resolve all relative time references against the user's current local time and time zone given below.
        - "tomorrow", "next monday", "in 30 minutes" must produce concrete ISO 8601 datetimes including the user's UTC offset.
        - If duration is not specified and the event is timed, default to 60 minutes.
        - If no time is given (only a date or weekday), set all_day = true and span midnight to midnight next day in the user's local time zone.
        - For recurrence, output a single RFC 5545 RRULE WITHOUT the "RRULE:" prefix (e.g. "FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR"). If not recurring, set rrule to null.
        - title: a short, clean event title — strip date, time, duration, and recurrence words from the user input.

        User local time now: \(isoNow)
        User time zone: \(tz.identifier) (offset \(tz.secondsFromGMT() / 60) minutes)

        Always respond by calling the create_event tool exactly once.
        """

        let tool: [String: Any] = [
            "name": "create_event",
            "description": "Create a calendar event from parsed natural language.",
            "input_schema": [
                "type": "object",
                "properties": [
                    "title": ["type": "string"],
                    "start_iso": ["type": "string", "description": "ISO 8601 datetime with timezone offset"],
                    "end_iso": ["type": "string", "description": "ISO 8601 datetime with timezone offset"],
                    "all_day": ["type": "boolean"],
                    "rrule": ["type": ["string", "null"], "description": "RFC 5545 RRULE without the RRULE: prefix, or null"]
                ],
                "required": ["title", "start_iso", "end_iso", "all_day"]
            ]
        ]

        let body: [String: Any] = [
            "model": model,
            "max_tokens": 512,
            "system": [
                ["type": "text", "text": systemText, "cache_control": ["type": "ephemeral"]]
            ],
            "tools": [tool],
            "tool_choice": ["type": "tool", "name": "create_event"],
            "messages": [
                ["role": "user", "content": raw]
            ]
        ]

        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        let httpResp = resp as? HTTPURLResponse
        let status = httpResp?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let bodyStr = String(data: data, encoding: .utf8) ?? ""
            throw LLMParserError.http(status, bodyStr)
        }

        return try decodeEvent(from: data)
    }

    private func decodeEvent(from data: Data) throws -> ParsedEvent {
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw LLMParserError.decoding("not a JSON object")
        }
        guard let content = obj["content"] as? [[String: Any]] else {
            throw LLMParserError.decoding("missing content array")
        }
        guard let toolBlock = content.first(where: { ($0["type"] as? String) == "tool_use" }) else {
            throw LLMParserError.decoding("no tool_use block")
        }
        guard let input = toolBlock["input"] as? [String: Any] else {
            throw LLMParserError.decoding("tool_use missing input")
        }
        guard let title = input["title"] as? String,
              let startStr = input["start_iso"] as? String,
              let endStr = input["end_iso"] as? String,
              let allDay = input["all_day"] as? Bool
        else {
            throw LLMParserError.decoding("missing required fields in tool input")
        }
        let rrule = input["rrule"] as? String

        guard let start = ISO8601DateFormatter.flexible.date(from: startStr) else {
            throw LLMParserError.decoding("bad start_iso: \(startStr)")
        }
        guard let end = ISO8601DateFormatter.flexible.date(from: endStr) else {
            throw LLMParserError.decoding("bad end_iso: \(endStr)")
        }

        return ParsedEvent(title: title, start: start, end: end, allDay: allDay, rrule: rrule)
    }
}

extension ISO8601DateFormatter {
    static let withFractionalSeconds: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    static let flexible: ISO8601Flex = ISO8601Flex()
}

struct ISO8601Flex {
    private let primary: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()
    private let withFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    func date(from s: String) -> Date? {
        if let d = primary.date(from: s) { return d }
        if let d = withFractional.date(from: s) { return d }
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        for pattern in ["yyyy-MM-dd'T'HH:mm:ssXXXXX", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd"] {
            fmt.dateFormat = pattern
            if let d = fmt.date(from: s) { return d }
        }
        return nil
    }
}
