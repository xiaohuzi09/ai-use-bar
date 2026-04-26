#!/usr/bin/env swift
// 生成 AiUseBar 的 macOS 应用图标 (AppIcon.appiconset + .icns)
// 用法: swift scripts/generate-icon.swift

import Foundation
import CoreGraphics
import ImageIO
import AppKit

// MARK: - 配置

let outputDir = FileManager.default.currentDirectoryPath + "/build/Icons"
let iconsetDir = outputDir + "/AppIcon.iconset"      // 用于 iconutil 生成 .icns
let appiconsetDir = outputDir + "/AppIcon.appiconset" // 用于 Xcode

// 颜色配置
let bgTop    = NSColor(red: 0.12, green: 0.14, blue: 0.18, alpha: 1.0)
let bgBottom = NSColor(red: 0.06, green: 0.07, blue: 0.10, alpha: 1.0)

// macOS AppIcon 尺寸
let sizes: [(point: Int, scale: Int)] = [
    (16, 1), (16, 2),
    (32, 1), (32, 2),
    (128, 1), (128, 2),
    (256, 1), (256, 2),
    (512, 1), (512, 2),
]

// MARK: - 绘制图标（返回指定像素尺寸）

func drawIcon(pixelSize: Int) -> NSImage? {
    let size = CGFloat(pixelSize)
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let cornerRadius = size * 0.223  // macOS Big Sur 圆角比例

    // 圆角矩形裁剪
    let path = NSBezierPath(roundedRect: rect.insetBy(dx: 1, dy: 1),
                            xRadius: cornerRadius, yRadius: cornerRadius)
    path.addClip()

    // 渐变背景（上到下）
    if let gradient = NSGradient(colors: [bgTop, bgBottom]) {
        gradient.draw(in: rect, angle: -90)
    }

    // 顶光效果
    if let highlight = NSGradient(colors: [
        NSColor(white: 1.0, alpha: 0.06),
        NSColor(white: 1.0, alpha: 0.0)
    ]) {
        let highlightRect = NSRect(x: 2, y: size * 0.5,
                                   width: size - 4, height: size * 0.48)
        let hr = NSBezierPath(roundedRect: highlightRect,
                              xRadius: cornerRadius * 0.8,
                              yRadius: cornerRadius * 0.8)
        hr.addClip()
        highlight.draw(in: highlightRect, angle: -90)
    }

    // 绘制 "AI" 文字
    let text = "AI"
    let fontSize = size * 0.50
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: CGFloat(fontSize), weight: .heavy),
        .foregroundColor: NSColor.white
    ]
    let attrStr = NSAttributedString(string: text, attributes: attrs)
    let strSize = attrStr.size()
    let textRect = NSRect(
        x: (size - strSize.width) / 2,
        y: (size - strSize.height) / 2 - size * 0.02,
        width: strSize.width,
        height: strSize.height
    )
    attrStr.draw(in: textRect)

    image.unlockFocus()
    return image
}

// MARK: - 保存 PNG（强制指定像素尺寸，不受 Retina scale 影响）

func savePNG(_ image: NSImage, pixelSize: Int, to path: String) -> Bool {
    let size = CGFloat(pixelSize)
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil,
                                      pixelsWide: pixelSize,
                                      pixelsHigh: pixelSize,
                                      bitsPerSample: 8,
                                      samplesPerPixel: 4,
                                      hasAlpha: true,
                                      isPlanar: false,
                                      colorSpaceName: .calibratedRGB,
                                      bytesPerRow: 0,
                                      bitsPerPixel: 0) else {
        return false
    }

    rep.size = NSSize(width: size, height: size)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(x: 0, y: 0, width: size, height: size),
               from: NSRect(x: 0, y: 0, width: image.size.width, height: image.size.height),
               operation: .copy, fraction: 1.0)
    NSGraphicsContext.restoreGraphicsState()

    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        return false
    }
    return (try? pngData.write(to: URL(fileURLWithPath: path), options: .atomic)) != nil
}

// MARK: - 主流程

print("正在生成 AiUseBar 图标...")

try? FileManager.default.createDirectory(atPath: iconsetDir, withIntermediateDirectories: true)
try? FileManager.default.createDirectory(atPath: appiconsetDir, withIntermediateDirectories: true)

// 生成 1024x1024 主图
print("绘制 1024x1024 主图...")
guard let masterImage = drawIcon(pixelSize: 1024) else {
    print("❌ 错误: 无法绘制图标")
    exit(1)
}
let masterPath = iconsetDir + "/icon_512x512@2x.png"
guard savePNG(masterImage, pixelSize: 1024, to: masterPath) else {
    print("❌ 错误: 无法保存主图")
    exit(1)
}

// 生成所有尺寸（保存到 .iconset，同时复制到 .appiconset）
var icons: [[String: Any]] = []

for (point, scale) in sizes {
    let pixelSize = point * scale
    let fileName = "icon_\(point)x\(point)\(scale > 1 ? "@\(scale)x" : "").png"
    let iconsetPath = iconsetDir + "/" + fileName
    let appiconsetPath = appiconsetDir + "/" + fileName

    if pixelSize == 1024 {
        // 主图已保存，复制到 .appiconset
        try? FileManager.default.copyItem(atPath: iconsetPath, toPath: appiconsetPath)
    } else {
        guard let scaledImage = drawIcon(pixelSize: pixelSize) else {
            print("❌ 错误: 无法绘制 \(pixelSize)x\(pixelSize)")
            continue
        }
        _ = savePNG(scaledImage, pixelSize: pixelSize, to: iconsetPath)
        try? FileManager.default.copyItem(atPath: iconsetPath, toPath: appiconsetPath)
    }

    icons.append([
        "size": "\(point)x\(point)",
        "idiom": "mac",
        "filename": fileName,
        "scale": "\(scale)x"
    ])
}

// Contents.json（用于 Xcode 的 .appiconset）
let contents: [String: Any] = [
    "images": icons,
    "info": [
        "author": "xcode",
        "version": 1
    ]
]
let contentsData = try! JSONSerialization.data(withJSONObject: contents, options: .prettyPrinted)
let contentsPath = appiconsetDir + "/Contents.json"
try! contentsData.write(to: URL(fileURLWithPath: contentsPath))

// 生成 .icns（iconutil 只认 .iconset 后缀）
let icnsTask = Process()
icnsTask.launchPath = "/usr/bin/iconutil"
icnsTask.arguments = ["-c", "icns", "-o", outputDir + "/AppIcon.icns", iconsetDir]
icnsTask.launch()
icnsTask.waitUntilExit()

if icnsTask.terminationStatus == 0 {
    print("✅ 完成!")
    print("   AppIcon.appiconset: \(appiconsetDir)")
    print("   AppIcon.icns:       \(outputDir)/AppIcon.icns")
    print("")
    print("使用方式:")
    print("  1. Xcode: 将 AppIcon.appiconset 拖到 Assets.xcassets 中")
    print("  2. 脚本打包: 将 AppIcon.icns 复制到 .app/Contents/Resources/")
    print("     并在 Info.plist 中添加 CFBundleIconFile = AppIcon")
} else {
    print("⚠️  iconutil 转换 icns 失败")
}
