import Foundation

public enum ArtworkSource: String, Sendable, Equatable {
    case itunes
    case deezer
    case none
}

public struct ArtworkLookupResult: Sendable, Equatable {
    public let remoteURL: URL?
    public let appleMusicURL: URL?
    public let source: ArtworkSource

    public init(remoteURL: URL?, appleMusicURL: URL? = nil, source: ArtworkSource) {
        self.remoteURL = remoteURL
        self.appleMusicURL = appleMusicURL
        self.source = source
    }

    public static let empty = ArtworkLookupResult(remoteURL: nil, appleMusicURL: nil, source: .none)
}

public enum ArtworkQueryHelper {
    public static func upgradeITunesArtworkURL(_ rawURL: String, size: Int = 600) -> String {
        var result = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if result.hasPrefix("http://") {
            result = "https://" + result.dropFirst("http://".count)
        }
        // Replace trailing dimensions like /100x100bb.jpg or /60x60bb-50.jpg
        let pattern = #"/\d+x\d+bb([-.][^/]+)?\.(jpg|jpeg|png|webp)$"#
        if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) {
            let range = NSRange(result.startIndex..<result.endIndex, in: result)
            if let match = regex.firstMatch(in: result, options: [], range: range),
               let fullRange = Range(match.range, in: result) {
                let extRange = Range(match.range(at: 2), in: result)
                let ext = extRange.map { String(result[$0]) } ?? "jpg"
                result.replaceSubrange(fullRange, with: "/\(size)x\(size)bb.\(ext)")
            }
        }
        return result
    }

    public static func cleanQueryComponent(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let patterns = [
            #"\s*[\(\[]\s*(feat\.?|ft\.?|featuring|with|prod\.?|deluxe|explicit|remaster(ed)?(\s+\d+)?|bonus track|radio edit|clean|version)[^\)\]]*[\)\]]"#,
            #"\s*-\s*(Single|EP|Deluxe(\s+Edition)?|Remaster(ed)?(\s+\d+)?)\s*$"#
        ]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) {
                let range = NSRange(text.startIndex..<text.endIndex, in: text)
                text = regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: "")
            }
        }
        return text
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    public static func primaryArtist(_ raw: String) -> String {
        let separators = [" feat. ", " feat ", " ft. ", " ft ", " & ", ", ", " x ", " X ", " / "]
        var candidate = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for sep in separators {
            if let range = candidate.range(of: sep, options: .caseInsensitive) {
                let prefix = String(candidate[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !prefix.isEmpty {
                    candidate = prefix
                }
            }
        }
        return candidate
    }

    public static func normalizeForComparison(_ raw: String) -> String {
        cleanQueryComponent(raw)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .replacingOccurrences(of: #"[^\p{L}\p{N}\s]"#, with: " ", options: .regularExpression)
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    public static func scoreCandidate(
        candidateTitle: String,
        candidateArtist: String,
        candidateAlbum: String,
        targetTitle: String,
        targetArtist: String,
        targetAlbum: String
    ) -> Int {
        let normCandTitle = normalizeForComparison(candidateTitle)
        let normTargetTitle = normalizeForComparison(targetTitle)
        let normCandArtist = normalizeForComparison(candidateArtist)
        let normTargetArtist = normalizeForComparison(primaryArtist(targetArtist))
        let normFullTargetArtist = normalizeForComparison(targetArtist)
        let normCandAlbum = normalizeForComparison(candidateAlbum)
        let normTargetAlbum = normalizeForComparison(targetAlbum)

        var score = 0

        if !normTargetTitle.isEmpty {
            if normCandTitle == normTargetTitle {
                score += 60
            } else if normCandTitle.contains(normTargetTitle) || normTargetTitle.contains(normCandTitle) {
                score += 35
            }
        }

        if !normTargetArtist.isEmpty {
            if normCandArtist == normFullTargetArtist || normCandArtist == normTargetArtist {
                score += 50
            } else if normCandArtist.contains(normTargetArtist) || normTargetArtist.contains(normCandArtist) {
                score += 30
            }
        }

        if !normTargetAlbum.isEmpty {
            if normCandAlbum == normTargetAlbum {
                score += 35
            } else if normCandAlbum.contains(normTargetAlbum) || normTargetAlbum.contains(normCandAlbum) {
                score += 20
            }
        }

        // Slight penalty for karaoke / tribute / cover hits when target isn't one
        let suspiciousTerms = ["karaoke", "tribute", "instrumental", "8 bit", "lullaby"]
        for term in suspiciousTerms {
            if normCandTitle.contains(term) && !normTargetTitle.contains(term) {
                score -= 40
            }
            if normCandArtist.contains(term) && !normFullTargetArtist.contains(term) {
                score -= 40
            }
        }

        return score
    }

    public static func appleMusicSearchURL(for track: TrackInfo) -> URL? {
        let artist = primaryArtist(track.artist.isEmpty ? track.albumArtist : track.artist)
        let title = cleanQueryComponent(track.title)
        let term = [artist, title]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard !term.isEmpty else { return nil }
        var components = URLComponents(string: "https://music.apple.com/search")
        components?.queryItems = [URLQueryItem(name: "term", value: term)]
        return components?.url
    }
}

public actor ArtworkLookupService {
    private struct ITunesSearchResponse: Decodable {
        let results: [ITunesItem]
    }

    private struct ITunesItem: Decodable {
        let trackName: String?
        let artistName: String?
        let collectionName: String?
        let artworkUrl100: String?
        let artworkUrl60: String?
        let trackViewUrl: String?
        let collectionViewUrl: String?
    }

    private struct DeezerSearchResponse: Decodable {
        let data: [DeezerTrack]
    }

    private struct DeezerTrack: Decodable {
        let title: String?
        let artist: DeezerArtist?
        let album: DeezerAlbum?
    }

    private struct DeezerArtist: Decodable {
        let name: String?
    }

    private struct DeezerAlbum: Decodable {
        let title: String?
        let cover_xl: String?
        let cover_big: String?
        let cover_medium: String?
    }

    private let session: URLSession
    private var cache: [String: (result: ArtworkLookupResult, cachedAt: Date)] = [:]
    private let positiveTTL: TimeInterval = 60 * 60 * 12 // 12 hours
    private let negativeTTL: TimeInterval = 60 * 10      // 10 minutes

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func lookupArtwork(for track: TrackInfo) async -> ArtworkLookupResult {
        guard track.hasTrackMetadata else { return .empty }
        let cacheKey = "\(track.artist.lowercased())|\(track.album.lowercased())|\(track.title.lowercased())"

        if let cached = cache[cacheKey] {
            let ttl = cached.result.remoteURL != nil ? positiveTTL : negativeTTL
            if Date().timeIntervalSince(cached.cachedAt) < ttl {
                return cached.result
            }
        }

        let countryCode = Locale.current.region?.identifier
        let artistClean = ArtworkQueryHelper.primaryArtist(track.artist)
        let titleClean = ArtworkQueryHelper.cleanQueryComponent(track.title)
        let albumClean = ArtworkQueryHelper.cleanQueryComponent(track.album)

        // 1. iTunes song search (exact term + local storefront, then global)
        let songQueries = deduplicatedNonEmpty([
            "\(track.artist) \(track.title)",
            "\(artistClean) \(titleClean)"
        ])

        for query in songQueries {
            if let hit = await searchITunes(
                term: query,
                entity: "song",
                country: countryCode,
                target: track,
                minScore: 45
            ) {
                cache[cacheKey] = (hit, Date())
                return hit
            }
            if countryCode != nil, let hit = await searchITunes(
                term: query,
                entity: "song",
                country: nil,
                target: track,
                minScore: 45
            ) {
                cache[cacheKey] = (hit, Date())
                return hit
            }
        }

        // 2. iTunes album fallback (helpful when song title differs slightly)
        if !albumClean.isEmpty {
            let albumQuery = "\(artistClean) \(albumClean)"
            if let hit = await searchITunes(
                term: albumQuery,
                entity: "album",
                country: countryCode,
                target: track,
                minScore: 30
            ) {
                cache[cacheKey] = (hit, Date())
                return hit
            }
        }

        // 3. Deezer public fallback
        if let deezerHit = await searchDeezer(target: track) {
            cache[cacheKey] = (deezerHit, Date())
            return deezerHit
        }

        let fallbackOnly = ArtworkLookupResult(
            remoteURL: nil,
            appleMusicURL: ArtworkQueryHelper.appleMusicSearchURL(for: track),
            source: .none
        )
        cache[cacheKey] = (fallbackOnly, Date())
        return fallbackOnly
    }

    private func deduplicatedNonEmpty(_ items: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in items {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, seen.insert(trimmed.lowercased()).inserted {
                result.append(trimmed)
            }
        }
        return result
    }

    private func searchITunes(
        term: String,
        entity: String,
        country: String?,
        target: TrackInfo,
        minScore: Int
    ) async -> ArtworkLookupResult? {
        var components = URLComponents(string: "https://itunes.apple.com/search")
        var items: [URLQueryItem] = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "media", value: "music"),
            URLQueryItem(name: "entity", value: entity),
            URLQueryItem(name: "limit", value: "8")
        ]
        if let country, !country.isEmpty {
            items.append(URLQueryItem(name: "country", value: country))
        }
        components?.queryItems = items
        guard let url = components?.url else { return nil }

        var request = URLRequest(url: url)
        request.timeoutInterval = 5

        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let decoded = try? JSONDecoder().decode(ITunesSearchResponse.self, from: data) else {
            return nil
        }

        var bestItem: ITunesItem?
        var bestScore = Int.min

        for candidate in decoded.results {
            guard candidate.artworkUrl100 != nil || candidate.artworkUrl60 != nil else { continue }
            let score = ArtworkQueryHelper.scoreCandidate(
                candidateTitle: candidate.trackName ?? candidate.collectionName ?? "",
                candidateArtist: candidate.artistName ?? "",
                candidateAlbum: candidate.collectionName ?? "",
                targetTitle: entity == "album" ? target.album : target.title,
                targetArtist: target.artist.isEmpty ? target.albumArtist : target.artist,
                targetAlbum: target.album
            )
            if score > bestScore {
                bestScore = score
                bestItem = candidate
            }
        }

        guard let winner = bestItem, bestScore >= minScore,
              let rawArt = winner.artworkUrl100 ?? winner.artworkUrl60 else {
            return nil
        }

        let upgraded = ArtworkQueryHelper.upgradeITunesArtworkURL(rawArt, size: 600)
        guard let artURL = URL(string: upgraded) else { return nil }

        let rawTrackURL = winner.trackViewUrl ?? winner.collectionViewUrl
        let resolvedAppleMusicURL: URL? = rawTrackURL.flatMap { str in
            let https = str.hasPrefix("http://") ? "https://" + str.dropFirst("http://".count) : str
            return URL(string: https)
        } ?? ArtworkQueryHelper.appleMusicSearchURL(for: target)

        return ArtworkLookupResult(remoteURL: artURL, appleMusicURL: resolvedAppleMusicURL, source: .itunes)
    }

    private func searchDeezer(target: TrackInfo) async -> ArtworkLookupResult? {
        let artist = ArtworkQueryHelper.primaryArtist(target.artist.isEmpty ? target.albumArtist : target.artist)
        let title = ArtworkQueryHelper.cleanQueryComponent(target.title)
        let query = "\(artist) \(title)".trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return nil }

        var components = URLComponents(string: "https://api.deezer.com/search")
        components?.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "limit", value: "6")
        ]
        guard let url = components?.url else { return nil }

        var request = URLRequest(url: url)
        request.timeoutInterval = 5

        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let decoded = try? JSONDecoder().decode(DeezerSearchResponse.self, from: data) else {
            return nil
        }

        var bestCover: String?
        var bestScore = Int.min

        for candidate in decoded.data {
            guard let cover = candidate.album?.cover_xl ?? candidate.album?.cover_big ?? candidate.album?.cover_medium else {
                continue
            }
            let score = ArtworkQueryHelper.scoreCandidate(
                candidateTitle: candidate.title ?? "",
                candidateArtist: candidate.artist?.name ?? "",
                candidateAlbum: candidate.album?.title ?? "",
                targetTitle: target.title,
                targetArtist: target.artist.isEmpty ? target.albumArtist : target.artist,
                targetAlbum: target.album
            )
            if score > bestScore {
                bestScore = score
                bestCover = cover
            }
        }

        guard let coverURLString = bestCover, bestScore >= 45 else { return nil }
        let httpsCover = coverURLString.hasPrefix("http://")
            ? "https://" + coverURLString.dropFirst("http://".count)
            : coverURLString
        guard let coverURL = URL(string: httpsCover) else { return nil }
        return ArtworkLookupResult(
            remoteURL: coverURL,
            appleMusicURL: ArtworkQueryHelper.appleMusicSearchURL(for: target),
            source: .deezer
        )
    }
}
