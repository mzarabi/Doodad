import AppKit
import CryptoKit
import Testing
@testable import Doodad

/// Uses private pasteboards and temporary folders, never the real clipboard or history.
@MainActor
struct ClipboardTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let cipher = ClipboardCipher(key: SymmetricKey(size: .bits256))
    var store: ClipboardStore { ClipboardStore(url: folder.appending(path: "clipboard.json"), cipher: cipher) }

    private func pasteboard(_ parts: [[NSPasteboard.PasteboardType: Data]]) -> NSPasteboard {
        let pasteboard = NSPasteboard.withUniqueName()
        pasteboard.clearContents()
        pasteboard.writeObjects(parts.map { part in
            let item = NSPasteboardItem()
            part.forEach { item.setData($1, forType: $0) }
            return item
        })
        return pasteboard
    }

    private func png(width: Int = 4, height: Int = 3) throws -> Data {
        let bitmap = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        return try #require(bitmap.representation(using: .png, properties: [:]))
    }

    /// Copies, stores, pastes to a second pasteboard and returns the item and that pasteboard.
    private func roundTrip(_ parts: [[NSPasteboard.PasteboardType: Data]]) throws -> (ClipboardItem, NSPasteboard) {
        let source = pasteboard(parts)
        defer { source.releaseGlobally() }
        let copy = try #require(ClipboardCopy(reading: source))
        let (item, blobs) = try #require(copy.makeItem())
        try store.write(blobs: blobs)
        let target = NSPasteboard.withUniqueName()
        #expect(item.write(to: target, store: store))
        return (item, target)
    }

    @Test func formattedTextKeepsItsFormatting() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let rtf = Data(#"{\rtf1 \b bold}"#.utf8)
        let (item, target) = try roundTrip([[.string: Data("bold".utf8), .rtf: rtf]])
        defer { target.releaseGlobally() }
        #expect(item.kind == .richText)
        #expect(target.data(forType: .rtf) == rtf)
        #expect(target.string(forType: .string) == "bold")

        #expect(item.write(to: target, store: store, plain: true))
        #expect(target.data(forType: .rtf) == nil)
        #expect(target.string(forType: .string) == "bold")
    }

    @Test func imagesAreKeptWithAThumbnail() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let image = try png()
        let (item, target) = try roundTrip([[.png: image]])
        defer { target.releaseGlobally() }
        #expect(item.kind == .image)
        #expect(item.searchText == "Image 4×3")
        #expect(item.thumbnail != nil)
        #expect(target.data(forType: .png) == image)
    }

    @Test func webImageIsAnImageNotALink() throws {
        let copy = ClipboardCopy(parts: [["public.png": try png(), "public.utf8-plain-text": Data("https://a.example/x.png".utf8)]])
        #expect(try #require(copy.makeItem()).item.kind == .image)
    }

    @Test func filesAreKeptAsLocationsOnly() throws {
        let urls = [URL(filePath: "/Users/Shared/one.txt"), URL(filePath: "/Users/Shared/two.png")]
        let source = pasteboard(urls.map {
            [.fileURL: $0.dataRepresentation, .string: Data($0.lastPathComponent.utf8), .png: Data([1])]
        })
        defer { source.releaseGlobally() }
        let copy = try #require(ClipboardCopy(reading: source))
        let (item, blobs) = try #require(copy.makeItem())
        #expect(item.kind == .files)
        #expect(item.filePaths == urls.map(\.path))
        #expect(blobs.isEmpty)
    }

    @Test func copyingFilesBackGivesTheFiles() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "report.txt")
        try Data("x".utf8).write(to: file)
        let target = NSPasteboard.withUniqueName()
        defer { target.releaseGlobally() }
        let item = ClipboardItem(kind: .files, searchText: file.path)
        #expect(item.write(to: target, store: store))
        #expect(target.data(forType: .fileURL) != nil)

        try FileManager.default.removeItem(at: file)
        #expect(item.isMissing)
        #expect(!item.write(to: target, store: store))
    }

    @Test func pictureFilesHaveAPreview() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "picture.png")
        try png(width: 64, height: 48).write(to: file)
        #expect(await FileThumbnail.generate(file.path, size: CGSize(width: 40, height: 40)) != nil)
        #expect(await FileThumbnail.generate(folder.appending(path: "gone.png").path, size: CGSize(width: 40, height: 40)) == nil)
    }

    @Test func fileReferencesBecomePaths() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "report.txt")
        try Data("x".utf8).write(to: file)
        // Core Foundation, because Swift's `URL` turns a reference straight back into a path.
        let reference = try #require(CFURLCreateFileReferenceURL(nil, file as CFURL, nil)).takeRetainedValue()
        let copy = ClipboardCopy(parts: [["public.file-url": Data((CFURLGetString(reference) as String).utf8)]])
        #expect(try #require(copy.makeItem()).item.filePaths.first?.hasSuffix("/report.txt") == true)
    }

    @Test func aPictureSharedAsATemporaryFileStaysAPicture() throws {
        let file = URL(filePath: "/tmp/shot.png").dataRepresentation
        let source = pasteboard([[.fileURL: file, .png: try png()]])
        defer { source.releaseGlobally() }
        let copy = try #require(ClipboardCopy(reading: source))
        #expect(copy.makeItem()?.item.kind == .image)
    }

    @Test func colorCodesAreColors() {
        let orange = PickedColor(red: 255, green: 122, blue: 61)
        for code in ["#FF7A3D", "#ff7a3dcc", "rgb(255, 122, 61)", "hsl(19, 100%, 62%)"] {
            let item = ClipboardCopy(parts: [["public.utf8-plain-text": Data(code.utf8)]]).makeItem()?.item
            #expect(item?.kind == .color, "\(code)")
        }
        #expect(PickedColor(code: "rgb(255 122 61 / 50%)") == orange)
        #expect(PickedColor(code: "#fff") == PickedColor(red: 255, green: 255, blue: 255))
        for code in ["#123", "#12345", "paint it #FF7A3D", "rgb(300, 0, 0)", "hello"] {
            #expect(PickedColor(code: code) == nil, "\(code)")
        }
    }

    @Test func colorsFromColorWellsAreKept() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let color = NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
        let data = try NSKeyedArchiver.archivedData(withRootObject: color, requiringSecureCoding: true)
        let (item, target) = try roundTrip([[.color: data]])
        defer { target.releaseGlobally() }
        #expect(item.kind == .color)
        #expect(item.searchText == "#FF0000")
        #expect(target.data(forType: .color) == data)
        #expect(target.string(forType: .string) == "#FF0000")
    }

    @Test func linksAndBlanks() throws {
        func item(_ text: String) -> ClipboardItem? {
            ClipboardCopy(parts: [["public.utf8-plain-text": Data(text.utf8)]]).makeItem()?.item
        }
        #expect(item("https://example.com/a")?.kind == .link)
        #expect(item("see https://example.com")?.kind == .text)
        #expect(item("  \n") == nil)
        #expect(item(String(repeating: "a", count: ClipboardCopy.maxTextLength + 1)) == nil)
    }

    @Test func passwordsAreNotRead() {
        let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
        let source = pasteboard([[.string: Data("hunter2".utf8), concealed: Data()]])
        defer { source.releaseGlobally() }
        #expect(ClipboardCopy(reading: source) == nil)
    }

    @Test func duplicatesMoveToTheTop() {
        var history = ClipboardHistory()
        ["one", "two", "one"].forEach { history.add(ClipboardItem(searchText: $0)) }
        #expect(history.items.map(\.searchText) == ["one", "two"])
    }

    @Test func limitsSizeButNotCount() {
        var history = ClipboardHistory()
        (0..<500).forEach { history.add(ClipboardItem(searchText: "item \($0)")) }
        #expect(history.items.count == 500)

        var sized = ClipboardHistory()
        for name in ["a", "b", "c"] {
            let representation = ClipboardRepresentation(type: "public.png", blob: name, size: 10)
            sized.add(ClipboardItem(kind: .image, searchText: name, parts: [[representation]]), sizeLimit: 25)
        }
        #expect(sized.items.map(\.searchText) == ["c", "b"])
    }

    @Test func oldItemsExpire() {
        let now = Date.now
        var history = ClipboardHistory()
        history.add(ClipboardItem(searchText: "old"), at: now.addingTimeInterval(-8 * 86_400))
        history.add(ClipboardItem(searchText: "new"), at: now.addingTimeInterval(-86_400))
        let keptForever = !history.expire(.forever, now: now)
        let removedAfterAWeek = history.expire(.week, now: now)
        #expect(keptForever && removedAfterAWeek)
        #expect(history.items.map(\.searchText) == ["new"])
    }

    @Test func shorteningRetentionDeletesTheData() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        var old = ClipboardItem(searchText: "old")
        old.date = .now.addingTimeInterval(-2 * 86_400)
        try store.save([old])
        let library = ClipboardLibrary(store: store, items: store.load())
        #expect(await library.setRetention(.week).count == 1)
        #expect(await library.setRetention(.day).isEmpty)
        #expect(store.load()?.isEmpty == true)
    }

    @Test func anUnreadableHistoryIsNotOverwritten() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: store.url)
        let library = ClipboardLibrary(store: store, items: store.load())
        _ = await library.setRetention(.day)
        #expect(try Data(contentsOf: store.url) == Data("not json".utf8))
    }

    @Test func disabledAppsAreNotRecorded() {
        let disabled = Set(Preferences.defaultDisabledApps)
        #expect(!ClipboardHistory.shouldRecord(sources: ["com.apple.Safari", "com.apple.Passwords"], disabled: disabled))
        #expect(ClipboardHistory.shouldRecord(sources: ["com.apple.Safari"], disabled: disabled))
    }

    @Test func copyingAgainCountsButReusingDoesNot() {
        let start = Date(timeIntervalSince1970: 1_000)
        var history = ClipboardHistory()
        history.add(ClipboardItem(searchText: "a"), at: start)
        history.add(ClipboardItem(searchText: "a"), at: start + 60)
        history.add(history.items[0], at: start + 120)
        #expect(history.items[0].copies == 2)
        #expect(history.items[0].firstCopied == start)
        #expect(history.items[0].date == start + 120)
    }

    @Test func pinnedItemsStayAndComeFirst() {
        let now = Date.now
        var history = ClipboardHistory()
        history.add(ClipboardItem(searchText: "keep"), at: now.addingTimeInterval(-30 * 86_400))
        history.add(ClipboardItem(searchText: "other"), at: now.addingTimeInterval(-20 * 86_400))
        history.add(ClipboardItem(searchText: "new"), at: now)
        history.togglePin(history.items.first { $0.searchText == "keep" }!.id)
        history.expire(.week, now: now)
        #expect(history.items.map(\.searchText) == ["new", "keep"])
        #expect(history.items.matching("").map(\.searchText) == ["keep", "new"])
        // Copying the same text again doesn't unpin it.
        history.add(ClipboardItem(searchText: "keep"), at: now)
        #expect(history.items.first?.isPinned == true)
        history.togglePin(history.items[0].id)
        #expect(history.items.allSatisfy { !$0.isPinned })
    }

    @Test func pinnedItemsSurviveTheSizeLimit() {
        var history = ClipboardHistory()
        for name in ["a", "b", "c"] {
            let representation = ClipboardRepresentation(type: "public.png", blob: name, size: 10)
            history.add(ClipboardItem(kind: .image, searchText: name, parts: [[representation]]), sizeLimit: 25)
            if name == "a" { history.togglePin(history.items[0].id) }
        }
        #expect(history.items.map(\.searchText) == ["c", "a"])
    }

    @Test func pinsAreSavedAndOldHistoriesAreUnpinned() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        var item = ClipboardItem(searchText: "x")
        item.isPinned = true
        try store.save([item])
        #expect(store.load()?.first?.isPinned == true)
        let old = try JSONDecoder().decode([ClipboardItem].self, from: Data(#"[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","text":"kept"}]"#.utf8))
        #expect(old.first?.isPinned == false)
    }

    @Test func actionsMenuListsWhatFitsTheItem() {
        let text = ClipboardItem(searchText: "hi")
        #expect(ClipboardAction.available(for: text) == [.paste, .copy, .showTransforms, .togglePin, .remove])
        #expect(ClipboardAction.transforms(for: text) == [.transform(.uppercase)])
        let image = ClipboardItem(kind: .image, searchText: "Image 2×2")
        #expect(ClipboardAction.available(for: image) == [.paste, .copy, .togglePin, .remove])
        let rich = ClipboardItem(kind: .richText, searchText: "hi")
        #expect(ClipboardAction.available(for: rich).contains(.pastePlain))
        let link = ClipboardItem(kind: .link, searchText: "https://example.com")
        #expect(ClipboardAction.available(for: link).contains(.openLink))
        var pinned = text
        pinned.isPinned = true
        #expect(ClipboardAction.togglePin.title(for: pinned) == "Unpin")
        #expect(ClipboardAction.togglePin.title(for: text) == "Pin")
    }

    @Test func transformsRewriteText() {
        #expect(ClipboardTransform.uppercase.apply(to: "Hello") == "HELLO")
        #expect(ClipboardTransform.lowercase.apply(to: "Hello") == "hello")
        #expect(ClipboardTransform.trim.apply(to: "  a b \n") == "a b")
        #expect(ClipboardTransform.decodeURL.apply(to: "a%20b%26c") == "a b&c")
        #expect(ClipboardTransform.decodeBase64.apply(to: "aGVsbG8gd29ybGQ=") == "hello world")
        #expect(ClipboardTransform.decodeBase64.apply(to: "aGVsbG8gd29ybGQ") == "hello world")
    }

    @Test func transformsThatWouldDoNothingAreLeftOut() {
        #expect(ClipboardTransform.lowercase.apply(to: "hello") == nil)
        #expect(ClipboardTransform.trim.apply(to: "   ") == nil)
        #expect(ClipboardTransform.decodeURL.apply(to: "100% sure") == nil)
        #expect(ClipboardTransform.decodeBase64.apply(to: "password") == nil)
        #expect(ClipboardTransform.formatJSON.apply(to: "{not json}") == nil)
        #expect(ClipboardTransform.formatJSON.apply(to: "42") == nil)
    }

    @Test func formattingJSONOnlyChangesSpacing() {
        let compact = #"{"b":0.1,"a":[1,{}],"c":"x, {y}: \"z\""}"#
        let formatted = """
        {
          "b": 0.1,
          "a": [
            1,
            {}
          ],
          "c": "x, {y}: \\"z\\""
        }
        """
        #expect(ClipboardTransform.formatJSON.apply(to: compact) == formatted)
        #expect(ClipboardTransform.formatJSON.apply(to: formatted) == nil)
    }

    @Test func menuSelectionStopsAtTheEnds() {
        #expect(ClipboardAction.moved(0, by: -1, count: 4) == 0)
        #expect(ClipboardAction.moved(3, by: 1, count: 4) == 3)
        #expect(ClipboardAction.moved(1, by: 1, count: 4) == 2)
        #expect(ClipboardAction.moved(0, by: 1, count: 0) == 0)
    }

    @Test func itemsAreGroupedByDay() {
        let now = Date.now
        func title(daysAgo: Int, pinned: Bool = false) -> String {
            var item = ClipboardItem(searchText: "x")
            item.date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: now)!
            item.isPinned = pinned
            return ClipboardSection.title(for: item, now: now)
        }
        #expect(title(daysAgo: 0) == "Today")
        #expect(title(daysAgo: 1) == "Yesterday")
        #expect(title(daysAgo: 4) == "Previous 7 Days")
        #expect(title(daysAgo: 20) == "Previous 30 Days")
        #expect(title(daysAgo: 90) == "Earlier")
        #expect(title(daysAgo: 90, pinned: true) == "Pinned")
    }

    @Test func emailsGetTheirOwnIcon() {
        #expect(ClipboardItem(searchText: "hello@raycast.com").symbol == "at")
        #expect(ClipboardItem(searchText: "not an email@x.com").symbol == "doc.text")
    }

    @Test func panelShortcuts() {
        #expect(ClipboardCommand(character: "k", modifiers: .command) == .showActions)
        #expect(ClipboardCommand(character: "k", modifiers: .control) == nil)

        #expect(ClipboardCommand(character: "d", modifiers: .command) == .togglePin)

        #expect(ClipboardCommand(character: "o", modifiers: .command) == .openLink)
        #expect(ClipboardCommand(character: "x", modifiers: .control) == .remove)
        #expect(ClipboardCommand(character: "p", modifiers: [.command, .capsLock]) == .nextFilter)
        #expect(ClipboardCommand(character: "c", modifiers: .command) == nil)
        #expect(ClipboardCommand(character: "x", modifiers: .command) == nil)
        #expect(ClipboardCommand(character: "o", modifiers: [.command, .shift]) == nil)
        #expect(ClipboardCommand(character: "p", modifiers: []) == nil)
    }

    @Test func removingAnEntryDeletesItsData() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = ClipboardLibrary(store: store, items: [])
        let items = await library.record(ClipboardCopy(parts: [["public.png": try png()]]))
        #expect(await library.remove(try #require(items.first).id).isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: store.blobFolder.path).isEmpty)
    }

    @Test func nothingIsStoredInTheClear() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = ClipboardLibrary(store: store, items: [])
        let items = await library.record(ClipboardCopy(parts: [["public.utf8-plain-text": Data("very secret".utf8)]]))
        let blob = try #require(items.first?.blobs.first)
        for file in [store.url, store.blobURL(blob)] {
            #expect(try Data(contentsOf: file).range(of: Data("very secret".utf8)) == nil)
        }
        #expect(blob != ClipboardCopy.hash(Data("very secret".utf8)))
        #expect(store.data(for: blob) == Data("very secret".utf8))
        #expect(store.load() == items)
    }

    @Test func oldHistoryIsEncryptedWithItsData() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: store.blobFolder, withIntermediateDirectories: true)
        let content = Data("plain content".utf8)
        try content.write(to: store.blobURL("old"))
        let representation = ClipboardRepresentation(type: "public.utf8-plain-text", blob: "old", size: content.count)
        let item = ClipboardItem(searchText: "plain content", parts: [[representation]])
        try JSONEncoder().encode([item]).write(to: store.url)

        let migrated = try #require(store.load())
        let blob = try #require(migrated.first?.blobs.first)
        #expect(store.data(for: blob) == content)
        #expect(try FileManager.default.contentsOfDirectory(atPath: store.blobFolder.path) == [blob])
        #expect(try Data(contentsOf: store.url).range(of: Data("plain".utf8)) == nil)
        #expect(store.load() == migrated)
    }

    @Test func aHistoryWithoutItsKeyIsKeptUntilCleared() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try store.save([ClipboardItem(searchText: "kept")])
        let saved = try Data(contentsOf: store.url)
        let other = ClipboardStore(url: store.url, cipher: ClipboardCipher(key: SymmetricKey(size: .bits256)))
        #expect(other.load() == nil)
        let library = ClipboardLibrary(store: other, items: other.load())
        _ = await library.record(ClipboardCopy(parts: [["public.utf8-plain-text": Data("new".utf8)]]))
        #expect(try Data(contentsOf: store.url) == saved)
        _ = await library.clear()
        #expect(other.load()?.isEmpty == true)
    }

    @Test func filtersByKindAndText() {
        let items = [ClipboardItem(searchText: "hello"), ClipboardItem(kind: .link, searchText: "https://hello.example")]
        #expect(items.matching("hello").count == 2)
        #expect(items.matching("hello", filter: .links).count == 1)
        #expect(items.matching("", filter: .images).isEmpty)
    }

    @Test func readsTheTextOnlyFormat() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let old = #"[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","text":"kept"}]"#
        try Data(old.utf8).write(to: store.url)
        let items = try #require(store.load())
        #expect(items.map(\.searchText) == ["kept"])
        try store.save(items)
        #expect(store.load() == items)
    }

    @Test func unreadableHistoryIsReportedNotEmptied() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: store.url)
        #expect(store.load() == nil)
    }

    @Test func clearingDeletesTheData() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = ClipboardLibrary(store: store, items: [])
        let items = await library.record(ClipboardCopy(parts: [["public.png": try png()]]))
        let blobs = { try FileManager.default.contentsOfDirectory(atPath: store.blobFolder.path) }
        #expect(try blobs().count == Set(items.flatMap(\.blobs)).count)
        let file = store.blobURL(try #require(items.first?.blobs.first))
        #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int == 0o600)
        #expect(await library.clear().isEmpty)
        #expect(try blobs().isEmpty)
    }
}
