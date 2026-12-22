import Foundation
import Testing
@testable import Doodad

/// Keeps the list in memory, and can be told to refuse reads or writes.
private final class FakeStore: LiveActivityStore, @unchecked Sendable {
    var list: [String]?
    var writable = true
    private(set) var writes = 0

    init(_ list: [String]? = []) { self.list = list }

    func hiddenClients() -> [String]? { list }

    func setHidden(_ hidden: Bool, ids: [String]) -> [String]? {
        guard let current = list else { return nil }
        guard writable else { return current }
        let updated = LiveActivityList.updated(current, ids: ids, hidden: hidden)
        if updated != current { writes += 1 }
        list = updated
        return updated
    }

    func canWrite() -> Bool { writable }

    func detectedClients() -> [LiveActivityClient] { [] }
}

struct LiveActivityListTests {
    @Test func addsAtTheEndWithoutRepeats() {
        let result = LiveActivityList.updated(["a", "b"], ids: ["b", "c", "c"], hidden: true)
        #expect(result == ["a", "b", "c"])
    }

    @Test func removesOnlyTheGivenApps() {
        let result = LiveActivityList.updated(["a", "b", "c"], ids: ["b", "x"], hidden: false)
        #expect(result == ["a", "c"])
    }

    @Test func dropsRepeatsAlreadyInTheList() {
        let result = LiveActivityList.updated(["a", "a", "b"], ids: [], hidden: true)
        #expect(result == ["a", "b"])
    }

    @Test func needsMacOS27_3AndTheSymbols() {
        func version(_ major: Int, _ minor: Int) -> OperatingSystemVersion {
            OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0)
        }
        #expect(LiveActivityList.isSupported(version: version(27, 3), hasSymbols: true))
        #expect(LiveActivityList.isSupported(version: version(28, 0), hasSymbols: true))
        #expect(!LiveActivityList.isSupported(version: version(27, 2), hasSymbols: true))
        #expect(!LiveActivityList.isSupported(version: version(26, 5), hasSymbols: true))
        #expect(!LiveActivityList.isSupported(version: version(27, 3), hasSymbols: false))
    }
}

struct LiveActivityChangeTests {
    @Test func hidesAnAppAndKeepsOthers() {
        let store = FakeStore(["other"])
        let change = LiveActivityController.change(true, ids: ["a"], store: store)
        #expect(store.list == ["other", "a"])
        #expect(change == .init(hidden: ["other", "a"], access: .allowed))
    }

    @Test func showsAnAppAgain() {
        let store = FakeStore(["a", "b"])
        let change = LiveActivityController.change(false, ids: ["a"], store: store)
        #expect(change.hidden == ["b"])
        #expect(change.access == .allowed)
    }

    @Test func learnsNothingWhenThereIsNothingToChange() {
        let store = FakeStore(["a"])
        let change = LiveActivityController.change(true, ids: ["a"], store: store)
        #expect(change == .init(hidden: ["a"], access: nil))
        #expect(store.writes == 0)
    }

    @Test func writesNothingWhenTheSavedListCantBeRead() {
        let store = FakeStore(nil)
        let change = LiveActivityController.change(true, ids: ["a"], store: store)
        #expect(change == .init(hidden: nil, access: nil))
        #expect(store.list == nil)
    }

    @Test func saysWhatWentWrong() {
        #expect(LiveActivityController.Change(hidden: nil, access: nil).message != nil)
        #expect(LiveActivityController.Change(hidden: [], access: .needed).message != nil)
        #expect(LiveActivityController.Change(hidden: ["a"], access: .allowed).message == nil)
        #expect(LiveActivityController.Change(hidden: ["a"], access: nil).message == nil)
    }

    @Test func reportsAChangeMacOSRefused() {
        let store = FakeStore([])
        store.writable = false
        let change = LiveActivityController.change(true, ids: ["a"], store: store)
        #expect(change == .init(hidden: [], access: .needed))
        #expect(store.list == [])
    }
}

struct LiveActivityClientTests {
    private func state(_ clients: [[String: Any]]) throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: ["clients": clients], format: .binary, options: 0)
    }

    @Test func readsAppsAndDropsThePrefix() throws {
        let data = try state([
            ["client": ["identityKey": "bundle:dev.zarabi.LeadKey", "displayName": "LeadKey", "bundlePath": "/Applications/LeadKey.app"]],
            ["client": ["identityKey": "path:/opt/tool/Thing.app", "bundlePath": "/opt/tool/Thing.app"]],
        ])
        let clients = LiveActivityClient.parse(data)
        #expect(clients.map(\.id) == ["dev.zarabi.LeadKey", "/opt/tool/Thing.app"])
        #expect(clients.map(\.name) == ["LeadKey", "Thing"])
    }

    @Test func sortsByNameAndSkipsRepeatsAndJunk() throws {
        let data = try state([
            ["client": ["identityKey": "bundle:b", "displayName": "Zed"]],
            ["client": ["identityKey": "bundle:a", "displayName": "alpha"]],
            ["client": ["identityKey": "bundle:a", "displayName": "alpha again"]],
            ["client": ["displayName": "No key"]],
            ["other": 1],
        ])
        #expect(LiveActivityClient.parse(data).map(\.name) == ["alpha", "Zed"])
    }

    @Test func missingOrBrokenStateIsEmpty() {
        #expect(LiveActivityClient.parse(nil).isEmpty)
        #expect(LiveActivityClient.parse(Data("nope".utf8)).isEmpty)
    }
}

struct LiveActivityLookupTests {
    /// Builds `<root>/Host.app/Contents/Library/LoginItems/Helper.app` with a bundle ID.
    private func makeHelper(id: String) throws -> String {
        let root = FileManager.default.temporaryDirectory.appending(path: "doodad-\(UUID().uuidString)")
        let contents = root.appending(path: "Host.app/Contents/Library/LoginItems/The Helper.app/Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        let info = try PropertyListSerialization.data(
            fromPropertyList: ["CFBundleIdentifier": id, "CFBundlePackageType": "APPL"], format: .xml, options: 0)
        try info.write(to: contents.appending(path: "Info.plist"))
        return root.path
    }

    @Test func findsAHelperInsideAnotherApp() throws {
        let root = try makeHelper(id: "test.doodad.helper")
        let client = LiveActivityClient.locate(bundleID: "test.doodad.helper", in: [root])
        #expect(client?.name == "The Helper")
        #expect(client?.path?.hasSuffix("Host.app/Contents/Library/LoginItems/The Helper.app") == true)
    }

    @Test func returnsNothingForAnUnknownID() throws {
        let root = try makeHelper(id: "test.doodad.helper")
        #expect(LiveActivityClient.locate(bundleID: "test.doodad.missing", in: [root]) == nil)
    }
}
