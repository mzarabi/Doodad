import AppKit
import Testing
@testable import Doodad

@MainActor
struct LinkCleanerTests {
    @Test func stripsTrackersAndKeepsTheRest() {
        #expect(LinkCleaner.clean("https://example.com/p?utm_source=x&id=5&fbclid=abc#top") == "https://example.com/p?id=5#top")
        #expect(LinkCleaner.clean("https://example.com/p?UTM_Medium=x&gclid=1") == "https://example.com/p")
        #expect(LinkCleaner.clean("  https://example.com/?q=a%20b&utm_id=1\n") == "https://example.com/?q=a%20b")
    }

    @Test func stripsGoogleShoppingIDs() {
        #expect(LinkCleaner.clean("https://steelseries.com/sv-se/gaming-headsets/arctis-nova-pro?srsltid=AY6E960_zXnr") == "https://steelseries.com/sv-se/gaming-headsets/arctis-nova-pro")
    }

    @Test func unwrapsRedirectsAndCleansWhereTheyLead() {
        let wrapped = "https://l.facebook.com/l.php?u=https%3A%2F%2Fwww.svenskfast.se%2Fbostad%2F475368%2F%3Futm_source%3Dfacebook%26fbclid%3DIw_aem&h=AUC&__tn__=%2CmH-R&c[0]=AUA"
        #expect(LinkCleaner.clean(wrapped) == "https://www.svenskfast.se/bostad/475368/")
        #expect(LinkCleaner.clean("https://www.google.com/url?q=https%3A%2F%2Fexample.com%2F%3Fid%3D1%26utm_source%3Dx&sa=D") == "https://example.com/?id=1")
        #expect(LinkCleaner.clean("https://l.facebook.com/l.php?u=notalink") == nil)
    }

    @Test func cleansTheFacebookLinkFromTheBugReport() {
        let link = "https://l.facebook.com/l.php?u=https%3A%2F%2Fwww.svenskfast.se%2Fbostadsratt%2Fgoteborg%2Fovre-hallegatan-50%2F475368%2F%3Futm_source%3Dfacebook%26utm_campaign%3Dsmart%26utm_content%3Dsmart_premium_(flex)%26fbclid%3DIwZXh0bg_aem_Jizh&h=AUCGxC_xxld&__tn__=%2CmH-R&c[0]=AUAplYg1"
        #expect(LinkCleaner.clean(link) == "https://www.svenskfast.se/bostadsratt/goteborg/ovre-hallegatan-50/475368/")
    }

    @Test func keepsFacebookRedirectsThatCantBeUnwrapped() {
        let link = "https://l.facebook.com/l.php?u=AUBfSw5guLm04e6y&h=AUBrUiT7xFnS&__cft__[0]=AZhCN9_p5Fv2&__tn__=%2C%3C%2CmH-R"
        #expect(LinkCleaner.clean(link) == "https://l.facebook.com/l.php?u=AUBfSw5guLm04e6y&h=AUBrUiT7xFnS")
    }

    @Test func stripsMoreVendorTrackers() {
        #expect(LinkCleaner.clean("https://example.com/a?id=1&hsa_acc=1&mtm_campaign=x&_ga=2.1&irclickid=z&cjevent=q&ELQCAMPAIGNID=1&mc_eid=u") == "https://example.com/a?id=1")
        #expect(LinkCleaner.clean("https://www.linkedin.com/in/someone?trk=public&lipi=urn&keep=1") == "https://www.linkedin.com/in/someone?keep=1")
        #expect(LinkCleaner.clean("https://example.com/?trk=1&source=news&referrer=home") == nil)
    }

    @Test func stripsNordicAffiliateIDs() {
        #expect(LinkCleaner.clean("https://www.elgiganten.se/product/1?awc=123_456&at_gd=abc&pjclid=x&color=black") == "https://www.elgiganten.se/product/1?color=black")
    }

    @Test func siteRulesOnlyApplyToThatSite() {
        #expect(LinkCleaner.clean("https://youtu.be/abc?si=xyz&t=30") == "https://youtu.be/abc?t=30")
        #expect(LinkCleaner.clean("https://open.spotify.com/track/1?si=x") == "https://open.spotify.com/track/1")
        #expect(LinkCleaner.clean("https://example.com/?si=x&ref=y") == nil)
        #expect(LinkCleaner.clean("https://www.amazon.com/dp/B0/ref=sr_1_1?pf_rd_p=1&tag=a&th=1") == "https://www.amazon.com/dp/B0?th=1")
    }

    @Test func leavesOtherTextAlone() {
        #expect(LinkCleaner.clean("https://example.com/p?id=5") == nil)
        #expect(LinkCleaner.clean("see https://example.com/?utm_source=x") == nil)
        #expect(LinkCleaner.clean("hello") == nil)
    }

    @Test func rewritesThePasteboardOnce() {
        let pasteboard = NSPasteboard.withUniqueName()
        let controller = LinkCleanerController(pasteboard: pasteboard)
        pasteboard.clearContents()
        pasteboard.setString("https://example.com/?utm_source=x&a=1", forType: .string)
        #expect(controller.check())
        #expect(pasteboard.string(forType: .string) == "https://example.com/?a=1")
        #expect(!controller.check())
    }
}
