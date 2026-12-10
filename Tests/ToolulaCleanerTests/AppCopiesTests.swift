import Foundation
import XCTest
@testable import ToolulaCleaner

/// 重复的应用: 同一个应用 ID 有好几份, 默认留一份, 其余可以移到废纸篓
final class AppCopiesTests: FakeHomeTestCase {

    func testFindsCopiesAndKeepsBestOne() throws {
        let keep = try app("Applications/Dummy Paint.app", bundleID: "com.example.dummypaint")
        let desk = try app("Desktop/Dummy Paint.app", bundleID: "com.example.dummypaint")
        let built = try app("Downloads/proj/Dummy Paint.app", bundleID: "com.example.dummypaint")
        try app("Desktop/Only Once.app", bundleID: "com.example.onlyonce")
        // 应用里面带的小应用、资源库里的应用: 不算
        try app("Applications/Dummy Paint.app/Contents/Helpers/Dummy Paint.app", bundleID: "com.example.dummypaint")
        try app("Library/Application Support/x/Dummy Paint.app", bundleID: "com.example.dummypaint")

        let groups = AppCopies.find().filter { $0.bundleID.hasPrefix("com.example.") }
        XCTAssertEqual(groups.map(\.bundleID), ["com.example.dummypaint"])
        let g = try XCTUnwrap(groups.first)
        XCTAssertEqual(Set(g.copies.map(\.url.path)), Set([keep, desk, built].map(\.path)))
        XCTAssertEqual(g.copies.first?.url.path, keep.path, "个人「应用程序」文件夹里的那份留下")
        XCTAssertFalse(g.copies[0].selected)
        XCTAssertTrue(g.copies.dropFirst().allSatisfy(\.selected))
        XCTAssertTrue(g.keepsOne)
        XCTAssertTrue(g.copies.allSatisfy { AppCopies.allowed($0.url) })
    }

    func testBuildFolderAndVersionOrder() {
        func copy(_ path: String, _ v: String) -> AppCopy {
            let u = URL(fileURLWithPath: path)
            return AppCopy(url: u, version: v, size: 0, lastUsed: nil, running: false, inBuildFolder: AppCopies.inBuildFolder(u), selected: false)
        }
        let h = home.path
        let a = copy(h + "/code/app/build/X.app", "2.0")
        let b = copy(h + "/Desktop/X.app", "1.0")
        let c = copy(h + "/Desktop/old/X.app", "1.5")
        XCTAssertTrue(a.inBuildFolder)
        XCTAssertFalse(b.inBuildFolder)
        XCTAssertEqual([a, b, c].sorted(by: AppCopies.keepFirst).map(\.version), ["1.5", "1.0", "2.0"],
                       "不是编译出来的优先, 再按版本新旧")
    }

    func testNotAllowedOutsideSafePlaces() throws {
        XCTAssertFalse(AppCopies.allowed(URL(fileURLWithPath: "/System/Applications/Calculator.app")))
        XCTAssertFalse(AppCopies.allowed(home.appendingPathComponent("Library/Application Support/x/Y.app")))
        XCTAssertFalse(AppCopies.allowed(home.appendingPathComponent("Desktop/notes.txt")))
        XCTAssertFalse(AppCopies.allowed(Bundle.main.bundleURL))
    }

    func testTrashCopy() throws {
        let u = try app("Desktop/Dummy Paint.app", bundleID: "com.example.dummypaint")
        let to = try XCTUnwrap(try AppCopies.trash(u))
        trashed.append(to)
        XCTAssertFalse(fm.fileExists(atPath: u.path))
        XCTAssertTrue(fm.fileExists(atPath: to.path))
    }
}
