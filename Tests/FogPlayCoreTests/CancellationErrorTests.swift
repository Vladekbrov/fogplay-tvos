import XCTest
@testable import FogPlayCore

final class CancellationErrorTests: XCTestCase {

    func testPOSIXCancelledIsCancellation() {
        // NSPOSIXErrorDomain 89 (ECANCELED) — системная отмена задачи.
        let error = NSError(domain: "NSPOSIXErrorDomain", code: 89)
        XCTAssertTrue(error.isSessionCancellation)
    }

    func testURLErrorCancelledIsCancellation() {
        let error = NSError(domain: "NSURLErrorDomain", code: -999)
        XCTAssertTrue(error.isSessionCancellation)
    }

    func testOperationCanceledTextIsCancellation() {
        let error = NSError(
            domain: "NSCustomDomain", code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Operation canceled"])
        XCTAssertTrue(error.isSessionCancellation)
    }

    func testOtherErrorsAreNotCancellation() {
        let refused = NSError(domain: "NSPOSIXErrorDomain", code: 61)
        XCTAssertFalse(refused.isSessionCancellation)

        let custom = NSError(
            domain: "FogPlay", code: 1,
            userInfo: [NSLocalizedDescriptionKey: "server said no"])
        XCTAssertFalse(custom.isSessionCancellation)
    }
}