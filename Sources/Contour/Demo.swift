import ContourCore
import Foundation

/// The scripted demo for `--demo`: which app is in front and what was just done.
enum ContourDemo {
    static func step(_ model: AppModel, at t: Double) {
        let safari = (name: "Safari", bundleID: "com.apple.Safari")
        let quickTime = (name: "QuickTime Player", bundleID: "com.apple.QuickTimePlayerX")
        let preview = (name: "Preview", bundleID: "com.apple.Preview")
        func slide(_ edge: ContourCore.Edge, _ action: SlideAction) -> String { "\(edge.title): \(action.title)" }

        switch t {
        case ..<1.5: model.previewShow(front: safari, activity: nil)
        case ..<3.5: model.previewShow(front: safari, activity: slide(.right, .volume))
        case ..<5.5: model.previewShow(front: safari, activity: slide(.top, .tabs))
        case ..<7: model.previewShow(front: safari, activity: "\(Corner.topRight.title): \(TapAction.mute.title)")
        case ..<8: model.previewShow(front: quickTime, activity: nil)
        case ..<10: model.previewShow(front: quickTime, activity: slide(.bottom, .seek))
        case ..<11: model.previewShow(front: preview, activity: nil)
        default: model.previewShow(front: preview, activity: slide(.top, .zoom))
        }
    }
}
