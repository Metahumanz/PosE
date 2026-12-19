import XCTest

final class MeasurementFlowUITests: XCTestCase {
    @MainActor
    func testSimulatedMeasurementSaveHistoryAndRemeasure() throws {
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["测量"].tap()

        let deskItem = app.buttons["measure-item-deskHeight"]
        XCTAssertTrue(deskItem.waitForExistence(timeout: 8), "测量项目按钮未出现")
        for identifier in [
            "measure-item-groundReference",
            "measure-item-deskHeight",
            "measure-item-chairHeight",
            "measure-item-monitorHeightFromDesk",
            "measure-item-sittingToMonitorDistance"
        ] {
            let item = app.buttons[identifier]
            XCTAssertTrue(item.exists && item.isHittable, "测量项目不可见或不可点击：\(identifier)")
        }

        // 未选择项目时点击测点应给出反馈，不产生点位
        app.buttons["space-point-desk"].tap()
        let feedback = app.staticTexts["measure-error"]
        XCTAssertTrue(feedback.waitForExistence(timeout: 2), "未选择项目时点击测点缺少反馈")
        XCTAssertTrue(feedback.label.contains("请先选择"), "反馈文案异常：\(feedback.label)")

        deskItem.tap()

        let ground = app.buttons["space-point-ground"]
        XCTAssertTrue(ground.waitForExistence(timeout: 5), "模拟空间测点未出现")
        ground.tap()
        app.buttons["space-point-desk"].tap()

        let result = app.staticTexts["measure-result"]
        XCTAssertTrue(result.waitForExistence(timeout: 3), "测量结果未出现")
        XCTAssertTrue(result.label.contains("74.0"), "测量结果文案异常：\(result.label)")
        attachScreenshot("01-measure-result")

        app.buttons["measure-save"].tap()
        XCTAssertTrue(app.staticTexts["measure-saved"].waitForExistence(timeout: 3), "保存成功提示未出现")
        attachScreenshot("02-measure-saved")

        // 查看测量历史：主列表不展示世界坐标，详情页保留
        app.buttons["measure-history"].tap()
        XCTAssertTrue(app.navigationBars["测量记录"].waitForExistence(timeout: 3), "历史页未打开")
        XCTAssertTrue(app.staticTexts["桌面高度"].waitForExistence(timeout: 3), "历史中未找到已保存记录")
        XCTAssertFalse(
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS '起点 ('")).firstMatch.exists,
            "测量历史主列表不应直接展示世界坐标"
        )
        attachScreenshot("03-measure-history")
        let row = app.buttons.matching(identifier: "measurement-record-row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 3), "测量记录行不可点击")
        row.tap()
        XCTAssertTrue(app.staticTexts["空间坐标（仅本次记录）"].waitForExistence(timeout: 3), "测量详情未保留空间坐标")
        attachScreenshot("04-measure-history-detail")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["测量记录"].waitForExistence(timeout: 3), "未返回测量记录列表")
        app.buttons["完成"].tap()

        // 重新测量
        let retry = app.buttons["measure-retry"]
        XCTAssertTrue(retry.waitForExistence(timeout: 3))
        retry.tap()
        XCTAssertFalse(app.staticTexts["measure-result"].exists, "重测后旧结果应被清除")
        ground.tap()
        app.buttons["space-point-desk"].tap()
        XCTAssertTrue(app.staticTexts["measure-result"].waitForExistence(timeout: 3), "重测结果未出现")
        app.buttons["measure-save"].tap()
        XCTAssertTrue(app.staticTexts["measure-saved"].waitForExistence(timeout: 3), "重测保存提示未出现")
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
