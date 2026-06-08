import Foundation
import CoreGraphics
import os

// MARK: Config

let displayDescriptor: [String : Any] = [
  "name": "Virtual Display",
  "maxPixelsWide": 6016,
  "maxPixelsHigh": 3384,
  "sizeInMillimeters": CGSize(width: 708.4, height: 398.5),
  "productID": 0x9243,
  "vendorID": 0x05AC,
  "serialNum": 0x0001,
]
let displayModes = [
  "1920x1080@60",
  "2560x1440@60",
  "3008x1692@60",
]

// MARK: Util

let logger = Logger(subsystem: "me.unterhund.virtualdisplay", category: "utility")

extension NSObject {
  func p_getValue(_ key: String) -> AnyObject {
    return self.perform(Selector((key))).takeUnretainedValue()
  }
  func p_setValue(_ key: String, with value: Any) {
    self.perform(Selector("set\(key.prefix(1).capitalized)\(key.dropFirst()):"), with: value)
  }
  
  func p_setUIntValue(_ key: String, _ value: UInt32) {
    let selector = NSSelectorFromString("set\(key.prefix(1).uppercased())\(key.dropFirst()):")
    let methodIMP = self.method(for: selector)
    unsafeBitCast(methodIMP, to: (@convention(c) (AnyObject?, Selector, UInt32) -> Void).self)(self, selector, value)
  }
}

@MainActor
func displayMode(width: UInt, height: UInt, refreshRate: CGFloat) -> NSObject {
  logger.debug("Create Display Mode: \(width)x\(height)@\(refreshRate)")
  guard let allocatedObject = NSClassFromString("CGVirtualDisplayMode")?.alloc() as? NSObject else {
    fatalError("Failed to get class CGVirtualDisplayMode")
  }
  let selector: Selector = NSSelectorFromString("initWithWidth:height:refreshRate:")
  let methodIMP: IMP = allocatedObject.method(for: selector)
  let result = unsafeBitCast(methodIMP, to: (@convention(c) (AnyObject?, Selector, UInt, UInt, CGFloat) -> NSObject).self)(allocatedObject, selector, width, height, refreshRate)
  return result
}

func logDisplays() {
  logger.debug("Logging displays")
  var onlineDisplays: [CGDirectDisplayID] = Array(repeating: 0, count: 10)
  var displayCount: UInt32 = 0
  CGGetOnlineDisplayList(10, &onlineDisplays, &displayCount)
  logger.debug("\(displayCount) displays in total: \(onlineDisplays.filter { $0 != 0 }.map { "\($0)\($0 == CGMainDisplayID() ? "*" : "")" }.joined(separator: ", "))")
}

// MARK: - Script

logger.info("Script Start")

// MARK: Virtual Display

var displayRetainer: NSObject? = nil
@MainActor
func launchVirtualDisplay() -> CGDirectDisplayID? {
  logger.info("Launch Virtual Display")
  
  if let displayRetainer = displayRetainer {
    logger.info("Virtual Display already exists")
    return displayRetainer.value(forKey: "displayID") as? CGDirectDisplayID
  }
  
  logDisplays()
  
  logger.debug("Creating CGVirtualDisplayDescriptor instance")
  guard let CGVirtualDisplayDescriptor = NSClassFromString("CGVirtualDisplayDescriptor") as? NSObject.Type else {
    fatalError("Failed to get class CGVirtualDisplayDescriptor")
  }
  let descriptor = CGVirtualDisplayDescriptor.init()
  displayDescriptor.forEach { descriptor.p_setValue($0, with: $1)}
  logger.debug("Display descriptor created")
  
  logger.debug("Creating CGVirtualDisplay instance")
  guard let allocatedObject = NSClassFromString("CGVirtualDisplay")?.alloc() as? NSObject else {
    fatalError("Failed to get class CGVirtualDisplay")
  }
  let selector: Selector = NSSelectorFromString("initWithDescriptor:")
  let methodIMP: IMP = allocatedObject.method(for: selector)
  let display = unsafeBitCast(methodIMP, to: (@convention(c) (AnyObject?, Selector, NSObject) -> NSObject).self)(allocatedObject, selector, descriptor)
  logger.debug("Display created")
  
  logger.debug("Creating CGVirtualDisplaySettings instance")
  guard let CGVirtualDisplaySettings = NSClassFromString("CGVirtualDisplaySettings") as? NSObject.Type else {
    fatalError("Failed to get class CGVirtualDisplaySettings")
  }
  let settings = CGVirtualDisplaySettings.init()
  settings.p_setUIntValue("hiDPI", 1)
  settings.perform(Selector(("setModes:")), with: (displayModes).compactMap {
    if let match = $0.firstMatch(of: /(\d+)x(\d+)@(\d+)/) {
      return displayMode(width: UInt(match.1) ?? 1920,
                         height: UInt(match.2) ?? 1080,
                         refreshRate: CGFloat(Double(match.3) ?? 60))
    }
    return nil
  })
  
  logger.debug("Display settings created")
  
  logger.debug("Applying settings to display")
  display.perform(Selector(("applySettings:")), with: settings)
  logger.debug("Display settings applied")
  displayRetainer = display
  
  let displayID = display.value(forKey: "displayID") as? CGDirectDisplayID
  logger.info("Virtual Display Launched: \(displayID ?? kCGNullDirectDisplay)")
  return displayID
}

@MainActor
func setMirrorDisplay(from sourceDisplayID: CGDirectDisplayID, to targetDisplayID: CGDirectDisplayID) {
  var configRef: CGDisplayConfigRef?
  CGBeginDisplayConfiguration(&configRef)
  logDisplays()
  CGConfigureDisplayMirrorOfDisplay(configRef, targetDisplayID, sourceDisplayID)
  let ret = CGCompleteDisplayConfiguration(configRef, .permanently)
  if (ret != .success) {
    logger.error("Error setting mirror display: \(ret.rawValue)")
  }
}

let mainDisplayID = CGMainDisplayID()
guard let virtualDisplayID = launchVirtualDisplay() else {
  fatalError("Failed to launch virtual display")
}
setMirrorDisplay(from: mainDisplayID, to: virtualDisplayID)

while (true) {
  logger.info("virtual display is running")
  sleep(5)
}
