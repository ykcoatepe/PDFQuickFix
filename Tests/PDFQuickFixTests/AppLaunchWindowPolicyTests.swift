import AppKit
@testable import PDFQuickFix
import XCTest

final class AppLaunchWindowPolicyTests: XCTestCase {
    func testApplicationDeclaresPDFSupport() throws {
        let bundle = Bundle(for: PDFQuickFixAppDelegate.self)
        let types = try XCTUnwrap(bundle.object(forInfoDictionaryKey: "CFBundleDocumentTypes") as? [[String: Any]])
        XCTAssertTrue(types.contains {
            ($0["LSItemContentTypes"] as? [String])?.contains("com.adobe.pdf") == true &&
                $0["CFBundleTypeRole"] as? String == "Editor"
        })
    }

    @MainActor
    func testFinderOpenCreatesOnlyPDFWindowsAndReleasesThemOnClose() throws {
        let delegate = PDFQuickFixAppDelegate()
        let existing = Set(NSApp.windows)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).PDF")
        let pdf = try XCTUnwrap(CGContext(url as CFURL, mediaBox: nil, nil))
        pdf.beginPDFPage(nil)
        pdf.endPDFPage()
        pdf.closePDF()
        defer { try? FileManager.default.removeItem(at: url) }

        XCTAssertTrue(delegate.applicationShouldOpenUntitledFile(NSApp))
        delegate.application(NSApp, open: [url.deletingPathExtension().appendingPathExtension("txt"),
                                           try XCTUnwrap(URL(string: "https://example.org/sample.pdf")), url])
        let opened = NSApp.windows.filter { !existing.contains($0) && $0.title == AppLaunchWindowPolicy.mainWindowTitle }
        XCTAssertEqual(opened.count, 1)
        XCTAssertFalse(delegate.applicationShouldOpenUntitledFile(NSApp))
        opened.forEach { $0.close() }
        XCTAssertTrue(delegate.applicationShouldOpenUntitledFile(NSApp))
    }

    func testFinderQuickActionReceiptCountsAsUserFacingWindow() {
        XCTAssertTrue(AppLaunchWindowPolicy.isUserFacingWindow(
            title: AppLaunchWindowPolicy.finderReceiptWindowTitle,
            isVisible: true,
            canBecomeMainOrKey: true
        ))
    }

    func testHiddenReceiptDoesNotCountAsUserFacingWindow() {
        XCTAssertFalse(AppLaunchWindowPolicy.isUserFacingWindow(
            title: AppLaunchWindowPolicy.finderReceiptWindowTitle,
            isVisible: false,
            canBecomeMainOrKey: true
        ))
    }

    func testMinimizedMainWindowCountsAsUserFacingWindow() {
        XCTAssertTrue(AppLaunchWindowPolicy.isUserFacingWindow(
            title: AppLaunchWindowPolicy.mainWindowTitle,
            isVisible: false,
            canBecomeMainOrKey: true,
            isMiniaturized: true
        ))
    }

    func testDockReopenWithNoVisibleWindowsIsHandledByAppDelegate() {
        XCTAssertFalse(AppLaunchWindowPolicy.shouldAllowDefaultReopen(hasUserFacingWindow: false))
    }

    func testNoUserFacingWindowRequiresFallbackWindow() {
        XCTAssertTrue(AppLaunchWindowPolicy.shouldOpenFallbackWindow(hasUserFacingWindow: false))
    }

    func testInitialLaunchDoesNotRequireFallbackWindow() {
        XCTAssertFalse(AppLaunchWindowPolicy.shouldOpenFallbackWindow(
            hasUserFacingWindow: false,
            trigger: .initialLaunch
        ))
    }

    func testFirstActivationUsesInitialLaunchFallbackPolicy() {
        let trigger = AppLaunchWindowPolicy.activationFallbackTrigger(hasCompletedInitialActivation: false)

        XCTAssertEqual(trigger, .initialLaunch)
        XCTAssertFalse(AppLaunchWindowPolicy.shouldOpenFallbackWindow(
            hasUserFacingWindow: false,
            trigger: trigger
        ))
    }

    func testLaterActivationCanOpenFallbackWindow() {
        let trigger = AppLaunchWindowPolicy.activationFallbackTrigger(hasCompletedInitialActivation: true)

        XCTAssertEqual(trigger, .activation)
        XCTAssertTrue(AppLaunchWindowPolicy.shouldOpenFallbackWindow(
            hasUserFacingWindow: false,
            trigger: trigger
        ))
    }

    func testExistingUserFacingWindowDoesNotRequireFallbackWindow() {
        XCTAssertFalse(AppLaunchWindowPolicy.shouldOpenFallbackWindow(hasUserFacingWindow: true))
    }

    func testDockReopenWithUserFacingWindowAllowsDefaultHandling() {
        XCTAssertTrue(AppLaunchWindowPolicy.shouldAllowDefaultReopen(hasUserFacingWindow: true))
    }

    func testAuxiliaryWindowDoesNotCountAsUserFacingWindow() {
        XCTAssertFalse(AppLaunchWindowPolicy.isUserFacingWindow(
            title: "AI Activity",
            isVisible: true,
            canBecomeMainOrKey: true
        ))
    }
}
