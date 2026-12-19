import XCTest

final class AnalysisScreenUITests: XCTestCase {
    @MainActor
    func testAnalysisScreenShowsStatsEnvironmentAndOriginSeparation() throws {
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["分析"].tap()

        XCTAssertTrue(app.navigationBars["智能分析"].waitForExistence(timeout: 8), "分析页未打开")
        XCTAssertTrue(app.staticTexts["姿态统计"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["环境摘要"].waitForExistence(timeout: 5))

        let badge = app.staticTexts["analysis-origin-badge"]
        XCTAssertTrue(badge.waitForExistence(timeout: 3), "来源标识未出现")
        XCTAssertTrue(badge.label.contains("真实"), "默认应展示真实记录标识：\(badge.label)")

        // 切换到模拟记录：明确标识，且不与真实记录混合
        app.buttons["模拟记录"].tap()
        XCTAssertTrue(app.staticTexts["analysis-origin-badge"].label.contains("模拟"), "未显示模拟记录标识")
        attachScreenshot("analysis-simulated-today")

        // 切换近七日
        app.buttons["近七日"].tap()
        XCTAssertTrue(app.staticTexts["姿态统计"].exists)
        attachScreenshot("analysis-simulated-7days")

        // 滚动检查 AI 综合分析区域与生成入口
        let generate = app.buttons["analysis-generate"]
        for _ in 0..<5 where !generate.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(generate.exists, "生成分析报告按钮未出现")
        attachScreenshot("analysis-ai-card")

        // 设置页提供四种语音文案风格
        app.tabBars.buttons["设置"].tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5))
        for style in ["温柔", "严厉", "幽默", "简洁"] {
            XCTAssertTrue(app.buttons[style].waitForExistence(timeout: 3), "缺少语音文案风格：\(style)")
        }
        app.buttons["幽默"].tap()
        XCTAssertTrue(app.buttons["幽默"].isSelected)
        attachScreenshot("settings-reminder-style")
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
