import Foundation

/// Strips tracking parameters from a link. Only parameters known to be tracking are removed, so
/// the link keeps working.
nonisolated enum LinkCleaner {
    /// Parameters named for a tracking company or campaign tool. Generic names like `source` or
    /// `referrer` are left out, since some sites use them for real.
    private static let trackers: Set<String> = [
        // Google, Microsoft, Facebook and other ad networks
        "fbclid", "gclid", "dclid", "gbraid", "wbraid", "msclkid", "yclid", "twclid", "ttclid", "tgclid",
        "li_fat_id", "srsltid", "gad_source", "gad_campaignid", "gclsrc", "googsrc", "_gl", "_ga", "ef_id",
        "s_kwcid", "mibextid", "fbadid", "fb_action_ids", "fb_action_types", "fb_comment_id", "fb_ref",
        "fb_source", "ysclid", "ymid", "ym_tracking_id", "wickedid", "iclid", "loclid", "pjclid", "sscid",
        "rb_clickid", "rtkcid", "clckid", "gps_adid", "guce_referrer", "guce_referrer_sig", "tduid",
        // Email and marketing tools
        "mc_cid", "mc_eid", "_hsenc", "_hsmi", "__hsfp", "__hssc", "__hstc", "hsctatracking", "mkt_tok",
        "vero_id", "vero_conv", "igshid", "oly_enc_id", "oly_anon_id", "_clde", "_cldee", "_bhlid", "_bdadid",
        "elq", "elqaid", "elqak", "elqat", "elqcampaignid", "elqtrackid", "ml_subscriber", "ml_subscriber_hash",
        "mindbox-click-id", "mindbox-message-key", "sms_click", "sms_source", "sms_uph", "_ope", "_openstat",
        "_ly_c", "_ly_r", "adobe_mc_ref", "adobe_mc_sdid", "_branch_match_id", "_branch_referrer",
        // Affiliate networks
        "cjdata", "cjevent", "awc", "at_gd", "irclickid", "irgwc", "ir_adid", "ir_campaignid", "ir_partnerid", "ranmid",
        "raneaid", "ransiteid", "admitad_uid", "winflncrtag", "x-clickref", "xtor", "wt_mc", "is_retargeting",
        "af_ad", "af_adset", "af_click_lookback", "af_xp", "tw_source", "tw_medium", "tw_profile_id",
    ]

    private static let trackerPrefixes = ["utm_", "mtm_", "hsa_", "bsft_", "adjust_", "oly_"]

    /// Parameters that only mean tracking on certain sites; `si` or `ref` can matter elsewhere.
    private static let siteTrackers: [(hosts: [String], keys: Set<String>)] = [
        (["youtube.com", "youtu.be"], ["si", "feature", "pp"]),
        (["spotify.com"], ["si"]),
        (["instagram.com"], ["igsh"]),
        (["linkedin.com"], ["trk", "trkinfo", "lipi", "midtoken", "midsig", "trackingid", "originalsubdomain"]),
        (["facebook.com"], ["__tn__", "__cft__", "__cft__[0]"]),
        (["x.com", "twitter.com"], ["s", "t", "ref_src", "ref_url"]),
        (["amazon."], ["tag", "ref", "ref_", "qid", "sr"]),
    ]

    /// Links that only forward to the address in one of their parameters.
    private static let redirects: [(host: String, path: String, key: String)] = [
        ("l.facebook.com", "/l.php", "u"), ("lm.facebook.com", "/l.php", "u"),
        ("l.instagram.com", "/", "u"),
        ("www.google.com", "/url", "q"), ("google.com", "/url", "q"),
    ]

    /// The cleaned link, or `nil` if `text` isn't a lone link or has nothing to remove. A link
    /// that forwards to another one is replaced by what it forwards to.
    static func clean(_ text: String) -> String? {
        let link = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard ClipboardCopy.isLink(link) else { return nil }
        let target = destination(of: link) ?? link
        let result = strip(target)
        return result == link ? nil : result
    }

    /// Read from the text itself: `URL` re-encodes characters like `[` and `%`.
    private static func destination(of link: String) -> String? {
        let (rest, _) = split(link, at: "#")
        let (base, query) = split(rest, at: "?")
        guard let query, let schemeEnd = base.range(of: "://") else { return nil }
        let address = base[schemeEnd.upperBound...]
        let host = address.prefix { $0 != "/" }.lowercased()
        let path = address.dropFirst(host.count).isEmpty ? "/" : String(address.dropFirst(host.count))
        guard let redirect = redirects.first(where: { $0.host == host && $0.path == path }) else { return nil }
        for pair in query.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1)
            if parts.count == 2, parts[0] == redirect.key,
               let target = String(parts[1]).removingPercentEncoding, ClipboardCopy.isLink(target) {
                return target
            }
        }
        return nil
    }

    private static func strip(_ link: String) -> String {
        guard let host = URL(string: link)?.host()?.lowercased() else { return link }

        let (rest, fragment) = split(link, at: "#")
        var (base, query) = split(rest, at: "?")
        let isAmazon = host.contains("amazon.")
        let keys = siteTrackers.filter { site in
            site.hosts.contains { $0.hasSuffix(".") ? host.contains($0) : host == $0 || host.hasSuffix("." + $0) }
        }.reduce(into: Set<String>()) { $0.formUnion($1.keys) }

        if isAmazon { base = base.replacing(/\/ref=[^\/]*/, with: "") }
        let kept = query?.split(separator: "&", omittingEmptySubsequences: true).filter { pair in
            let raw = String(pair.prefix { $0 != "=" }).lowercased()
            let key = raw.removingPercentEncoding ?? raw
            return !(isTracker(key) || keys.contains(key) || (isAmazon && (key.hasPrefix("pf_rd_") || key.hasPrefix("pd_rd_"))))
        }
        var result = base
        if let kept, !kept.isEmpty { result += "?" + kept.joined(separator: "&") }
        if let fragment { result += "#" + fragment }
        return result
    }

    private static func isTracker(_ key: String) -> Bool {
        trackers.contains(key) || trackerPrefixes.contains { key.hasPrefix($0) }
    }

    private static func split(_ text: String, at separator: Character) -> (String, String?) {
        guard let index = text.firstIndex(of: separator) else { return (text, nil) }
        return (String(text[..<index]), String(text[text.index(after: index)...]))
    }
}
