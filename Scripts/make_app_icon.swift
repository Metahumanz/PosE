import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()
let bitmapInfo = CGImageAlphaInfo.noneSkipLast.rawValue
guard let ctx = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: size * 4,
    space: colorSpace,
    bitmapInfo: bitmapInfo
) else { fatalError("context") }

// CoreGraphics 坐标原点在左下；转换为以左上角为原点的设计坐标。
ctx.translateBy(x: 0, y: CGFloat(size))
ctx.scaleBy(x: 1, y: -1)
let s = CGFloat(size)

func rgb(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(
        colorSpace: colorSpace,
        components: [
            CGFloat((hex >> 16) & 0xFF) / 255,
            CGFloat((hex >> 8) & 0xFF) / 255,
            CGFloat(hex & 0xFF) / 255,
            alpha
        ]
    )!
}

// 背景：青绿到深青渐变，保留健康科技感。
let bg = CGGradient(
    colorsSpace: colorSpace,
    colors: [rgb(0x0BA7A6), rgb(0x0C7F95), rgb(0x075A78)] as CFArray,
    locations: [0, 0.55, 1]
)!
ctx.drawLinearGradient(
    bg,
    start: CGPoint(x: 80, y: 40),
    end: CGPoint(x: 960, y: 1024),
    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
)

// 柔和径向高光，增加图标质感与呼吸空间。
let glow = CGGradient(
    colorsSpace: colorSpace,
    colors: [rgb(0x7CF2DA, alpha: 0.38), rgb(0x7CF2DA, alpha: 0)] as CFArray,
    locations: [0, 1]
)!
ctx.drawRadialGradient(
    glow,
    startCenter: CGPoint(x: 300, y: 240),
    startRadius: 0,
    endCenter: CGPoint(x: 300, y: 240),
    endRadius: 620,
    options: []
)

// 空间参考圆弧：表达评估、平衡与空间测量。
ctx.saveGState()
ctx.setStrokeColor(rgb(0xFFFFFF, alpha: 0.18))
ctx.setLineWidth(22)
ctx.setLineCap(.round)
let arcCenter = CGPoint(x: 512, y: 512)
let arcRadius: CGFloat = 372
ctx.addArc(center: arcCenter, radius: arcRadius, startAngle: -2.55, endAngle: -0.62, clockwise: false)
ctx.strokePath()
ctx.restoreGState()

// 小型参考刻度与基线：克制的测量标记。
ctx.saveGState()
ctx.setStrokeColor(rgb(0xFFFFFF, alpha: 0.26))
ctx.setLineWidth(16)
ctx.setLineCap(.round)
ctx.move(to: CGPoint(x: 245, y: 842))
ctx.addLine(to: CGPoint(x: 800, y: 842))
ctx.strokePath()

ctx.setStrokeColor(rgb(0xFFFFFF, alpha: 0.20))
ctx.setLineWidth(14)
ctx.move(to: CGPoint(x: 245, y: 276))
ctx.addLine(to: CGPoint(x: 245, y: 842))
ctx.strokePath()
ctx.move(to: CGPoint(x: 218, y: 276))
ctx.addLine(to: CGPoint(x: 272, y: 276))
ctx.strokePath()
ctx.move(to: CGPoint(x: 218, y: 842))
ctx.addLine(to: CGPoint(x: 272, y: 842))
ctx.strokePath()
ctx.restoreGState()

// 抽象人体坐姿轮廓：头部、脊柱曲线、大腿与小腿。
// 头部
ctx.saveGState()
ctx.setFillColor(rgb(0xFFFFFF))
let headRect = CGRect(x: 555 - 76, y: 270 - 76, width: 152, height: 152)
ctx.fillEllipse(in: headRect)
ctx.restoreGState()

// 主体线条：使用圆角粗线，缩小后仍清晰可辨。
ctx.saveGState()
ctx.setStrokeColor(rgb(0xFFFFFF))
ctx.setLineWidth(84)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)

// 脊柱/躯干：自然平衡的轻微 S 曲线
let spine = CGMutablePath()
spine.move(to: CGPoint(x: 540, y: 386))
spine.addCurve(
    to: CGPoint(x: 488, y: 520),
    control1: CGPoint(x: 524, y: 430),
    control2: CGPoint(x: 470, y: 466)
)
spine.addCurve(
    to: CGPoint(x: 512, y: 654),
    control1: CGPoint(x: 506, y: 574),
    control2: CGPoint(x: 525, y: 612)
)
ctx.addPath(spine)
ctx.strokePath()

// 髋部到大腿
let thigh = CGMutablePath()
thigh.move(to: CGPoint(x: 512, y: 654))
thigh.addLine(to: CGPoint(x: 710, y: 700))
ctx.addPath(thigh)
ctx.strokePath()

// 小腿
let shin = CGMutablePath()
shin.move(to: CGPoint(x: 710, y: 700))
shin.addLine(to: CGPoint(x: 710, y: 820))
ctx.addPath(shin)
ctx.strokePath()
ctx.restoreGState()

// 平衡评估点：一个明亮的小圆点强调“评估/智能”。
ctx.saveGState()
ctx.setFillColor(rgb(0xCBFFEA))
let dot = CGRect(x: 512 - 20, y: 512 - 20, width: 40, height: 40)
ctx.fillEllipse(in: dot)
ctx.restoreGState()

guard let image = ctx.makeImage() else { fatalError("image") }
let url = URL(fileURLWithPath: "/tmp/AppIcon-1024.png")
guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fatalError("destination")
}
CGImageDestinationAddImage(dest, image, nil)
guard CGImageDestinationFinalize(dest) else { fatalError("finalize") }
print("wrote \(url.path)")
