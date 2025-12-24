import Foundation
import UIKit
import Display
import AsyncDisplayKit
import ComponentFlow
import TelegramPresentationData

public final class SwitchComponent: Component {
    public typealias EnvironmentType = Empty
    
    let tintColor: UIColor?
    let value: Bool
    let valueUpdated: (Bool) -> Void
    
    public init(
        tintColor: UIColor? = nil,
        value: Bool,
        valueUpdated: @escaping (Bool) -> Void
    ) {
        self.tintColor = tintColor
        self.value = value
        self.valueUpdated = valueUpdated
    }
    
    public static func ==(lhs: SwitchComponent, rhs: SwitchComponent) -> Bool {
        if lhs.tintColor != rhs.tintColor {
            return false
        }
        if lhs.value != rhs.value {
            return false
        }
        return true
    }
    
    public final class View: UIView {
        private let switchView: UIControl
    
        private var component: SwitchComponent?
        
        override init(frame: CGRect) {
            if #available(iOS 26.0, *) {
                self.switchView = UISwitch()
            } else {
                self.switchView = LiquidSwitchView()
            }
            
            super.init(frame: frame)
            
            self.addSubview(self.switchView)
            
            self.switchView.addTarget(self, action: #selector(self.valueChanged(_:)), for: .valueChanged)
        }
        
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }
        
        @objc func valueChanged(_ sender: Any) {
            if let view = self.switchView as? UISwitch {
                self.component?.valueUpdated(view.isOn)
            } else if let view = self.switchView as? LiquidSwitchView {
                self.component?.valueUpdated(view.isOn)
            }
        }
        
        func update(component: SwitchComponent, availableSize: CGSize, state: EmptyComponentState, environment: Environment<EnvironmentType>, transition: ComponentTransition) -> CGSize {
            self.component = component
            
            if let view = self.switchView as? UISwitch {
                view.tintColor = component.tintColor
                view.setOn(component.value, animated: !transition.animation.isImmediate)
                view.sizeToFit()
            } else if let view = self.switchView as? LiquidSwitchView {
                if let color = component.tintColor {
                    view.onTintColor = color // Component tint usually means 'on' color for switch
                    view.offTintColor = color.withAlphaComponent(0.5) // Approximate legacy behavior or keep default
                }
                view.setOn(component.value, animated: !transition.animation.isImmediate)
                // LiquidSwitchView has intrinsic content size logic, usually fixed
            }
            
            // Layout (Center or Fill?)
            // UISwitch sizeToFit logic was:
            // self.switchView.sizeToFit()
            // self.switchView.frame = CGRect(origin: .zero, size: self.switchView.frame.size)
            // return self.switchView.frame.size
            
            let size: CGSize
            if let view = self.switchView as? UISwitch {
                size = view.frame.size // set by sizeToFit
            } else {
                 size = CGSize(width: 70, height: 29) // Liquid size
            }
            self.switchView.frame = CGRect(origin: .zero, size: size)
            
            return size
        }
    }

    public func makeView() -> View {
        return View(frame: CGRect())
    }
    
    public func update(view: View, availableSize: CGSize, state: EmptyComponentState, environment: Environment<EnvironmentType>, transition: ComponentTransition) -> CGSize {
        return view.update(component: self, availableSize: availableSize, state: state, environment: environment, transition: transition)
    }
}
