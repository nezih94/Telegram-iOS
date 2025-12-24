import Foundation
import UIKit
import AsyncDisplayKit

private final class SwitchNodeViewLayer: CALayer {
    override func setNeedsDisplay() {
    }
}

private final class SwitchNodeView: UISwitch {
    override class var layerClass: AnyClass {
        if #available(iOS 26.0, *) {
            return super.layerClass
        } else {
            return SwitchNodeViewLayer.self
        }
    }
}

open class SwitchNode: ASDisplayNode {
    public var valueUpdated: ((Bool) -> Void)?
    
    public var frameColor = UIColor(rgb: 0xe0e0e0) {
        didSet {
            if self.isNodeLoaded {
                if oldValue != self.frameColor {
                    if let view = self.view as? UISwitch {
                        view.tintColor = self.frameColor
                    } else if let view = self.view as? LiquidSwitchView {
                        view.offTintColor = self.frameColor
                    }
                }
            }
        }
    }
    public var handleColor = UIColor(rgb: 0xffffff) {
        didSet {
            if self.isNodeLoaded {
                if self.view is UISwitch {
                    // TODO: handle UISwitch
                } else if let view = self.view as? LiquidSwitchView {
                    view.thumbColor = self.handleColor
                }
            }
        }
    }
    public var contentColor = UIColor(rgb: 0x42d451) {
        didSet {
            if self.isNodeLoaded {
                if oldValue != self.contentColor {
                    if let view = self.view as? UISwitch {
                        view.onTintColor = self.contentColor
                    } else if let view = self.view as? LiquidSwitchView {
                        view.onTintColor = self.contentColor
                    }
                }
            }
        }
    }
    
    private var _isOn: Bool = false
    public var isOn: Bool {
        get {
            return self._isOn
        } set(value) {
            if (value != self._isOn) {
                self._isOn = value
                if self.isNodeLoaded {
                    if let view = self.view as? UISwitch {
                        view.setOn(value, animated: false)
                    } else if let view = self.view as? LiquidSwitchView {
                        view.setOn(value, animated: false)
                    }
                }
            }
        }
    }
    
    override public init() {
        super.init()
        
        self.setViewBlock({
            if #available(iOS 26.0, *) {
                return SwitchNodeView()
            } else {
                return LiquidSwitchView()
            }
        })
    }
    
    override open func didLoad() {
        super.didLoad()
        
        self.view.isAccessibilityElement = false
        
        if let view = self.view as? UISwitch {
            view.backgroundColor = self.backgroundColor
            view.tintColor = self.frameColor
            view.onTintColor = self.contentColor
            view.setOn(self._isOn, animated: false)
            view.addTarget(self, action: #selector(switchValueChanged(_:)), for: .valueChanged)
        } else if let view = self.view as? LiquidSwitchView {
            view.backgroundColor = self.backgroundColor
            view.offTintColor = self.frameColor
            view.onTintColor = self.contentColor
            view.thumbColor = self.handleColor
            view.setOn(self._isOn, animated: false)
            view.addTarget(self, action: #selector(liquidSwitchValueChanged(_:)), for: .valueChanged)
        }
    }
    
    public func setOn(_ value: Bool, animated: Bool) {
        self._isOn = value
        if self.isNodeLoaded {
            if let view = self.view as? UISwitch {
                view.setOn(value, animated: animated)
            } else if let view = self.view as? LiquidSwitchView {
                view.setOn(value, animated: animated)
            }
        }
    }
    
    override open func calculateSizeThatFits(_ constrainedSize: CGSize) -> CGSize {
        if #available(iOS 26.0, *) {
            return CGSize(width: 51.0, height: 31.0)
        } else {
            return CGSize(width: 62.0, height: 28.0) // Matches LiquidSwitchView intrinsic size
        }
    }
    
    @objc func switchValueChanged(_ view: UISwitch) {
        self._isOn = view.isOn
        self.valueUpdated?(view.isOn)
    }
    
    @objc func liquidSwitchValueChanged(_ view: LiquidSwitchView) {
        self._isOn = view.isOn
        self.valueUpdated?(view.isOn)
    }
}
