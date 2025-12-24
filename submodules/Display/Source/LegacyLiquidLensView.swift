import UIKit

public class LegacyLiquidLensView: UIControl, UIGestureRecognizerDelegate {
    


    
    public static let baseWidth: CGFloat = 84.0

    public override var intrinsicContentSize: CGSize {
        return CGSize(width: 200, height: 29)
    }

    public var value: Float = 0.0 {
        didSet {


            if value < 0.0 { value = 0.0 }
            if value > 1.0 { value = 1.0 }
            
            updateState(animated: true)
            sendActions(for: .valueChanged)
        }
    }
    
    public var thumbColor: UIColor = .white {
        didSet {
        
        }
    }
    


    public let lensView = LegacyLiquidGlassView()
    


    public weak var targetView: UIView? {
        get { return lensView.targetView }
        set {
            lensView.targetView = newValue
        }
    }
    


    
    private let thumbPadding: CGFloat = 0.0
    
    public weak var lensContainer: UIView? {
        didSet {
            if let container = self.lensContainer {
                if self.lensView.superview != container {
                    container.addSubview(self.lensView)
                }
            } else {
                 if self.lensView.superview != self {
                     self.addSubview(self.lensView)
                 }
            }
            if self.frame != .zero {
                self.updateThumbFrame()
            }
        }
    }
    


    private var panStartLocation: CGPoint = .zero
    private var panStartValue: Float = 0
    private var isEnlarged: Bool = false
    private var isPulsing: Bool = false
    
    private let feedbackGenerator = UISelectionFeedbackGenerator()
    private let impactGenerator = UIImpactFeedbackGenerator(style: .light)
    


    private var activeAnimationProxy: AnimationProxy?
    private let proxyView = UIView()

    


    
    public init(frame: CGRect, lensContainer: UIView?) {
        self.lensContainer = lensContainer
        super.init(frame: frame)
        setupUI()
        setupGestures()
    }
    
    public override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
        setupGestures()
    }
    
    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
        setupGestures()
    }
    


    
    public override func didMoveToSuperview() {
        super.didMoveToSuperview()
        if let container = lensContainer, lensView.superview != container {
            container.addSubview(lensView)
        }
    }
    
    public override func removeFromSuperview() {
        super.removeFromSuperview()
        lensView.removeFromSuperview()
    }
    


    
    private func setupUI() {


        if frame.size == .zero {
            frame.size = self.intrinsicContentSize
        }
        


        addSubview(proxyView)
        proxyView.isHidden = true
        proxyView.alpha = 0
        


        if let container = lensContainer {
            container.addSubview(lensView)
        } else {
            addSubview(lensView)
        }
        
        lensView.isUserInteractionEnabled = false


        lensView.cornerRadius = 100
        lensView.refractionHeight = 20
        lensView.refractionAmount = 0
        lensView.resumeDisplay()
        lensView.tintOpacity = 0.05
        lensView.tintColor = .black
        lensView.isMetalEnabled = false
        lensView.shadowIntensity = 0.0
        lensView.highlightIntensity = 0.0
        lensView.contentScale = 1.0
    }
    
    private func setupGestures() {
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.delegate = self
        addGestureRecognizer(pan)
    }
    
    public override func layoutSubviews() {
        super.layoutSubviews()
        


        updateThumbFrame()
    }
    
    private func updateThumbFrame() {


        let paddingW: CGFloat = 8.0

        let baseHeight: CGFloat = 56.0
        let baseWidth: CGFloat = LegacyLiquidLensView.baseWidth
        


        let scale: CGFloat = isEnlarged ? 1.2 : 1.0

        let currentWidth = baseWidth * scale
        let currentHeight = baseHeight * scale
        
        let centerY = bounds.midY
        
        let isPanning = gestureRecognizers?.contains(where: { $0 is UIPanGestureRecognizer && ($0.state == .began || $0.state == .changed) }) ?? false
        
        if !isPanning {


            let availableWidth = bounds.width - (paddingW * 2) - baseWidth
            let targetX = paddingW + (availableWidth * CGFloat(value)) + (baseWidth / 2)
            
            let localFrame = CGRect(
                x: targetX - currentWidth/2,
                y: centerY - currentHeight/2,
                width: currentWidth,
                height: currentHeight
            )
            
            if let container = lensContainer {
                lensView.frame = self.convert(localFrame, to: container)
            } else {
                lensView.frame = localFrame
            }
        }
        
        lensView.cornerRadius = currentHeight / 2
    }
    


    
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        let location = touch.location(in: self)
        let thumbFrameLocal = self.convert(lensView.bounds, from: lensView)


        let hitFrame = thumbFrameLocal.insetBy(dx: -20, dy: -20)
        return hitFrame.contains(location)
    }



    
    public override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        


        guard let touch = touches.first else { return }
        let location = touch.location(in: self)
        let thumbFrameLocal = self.convert(lensView.bounds, from: lensView)
        let hitFrame = thumbFrameLocal.insetBy(dx: -20, dy: -20)
        
        if hitFrame.contains(location) {
            feedbackGenerator.prepare()
        }
    }
    
    public override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
    }
    
    public override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
    }
    
    public func setLifted(_ lifted: Bool, animated: Bool, completion: ((Bool) -> Void)? = nil) {
        let duration: TimeInterval = animated ? 0.5 : 0.0
        self.animateThumb(enlarged: lifted, duration: duration, completion: completion)
    }

    private func animateThumb(enlarged: Bool, duration: TimeInterval = 0.5, completion: ((Bool) -> Void)? = nil) {
        if enlarged {
             lensView.isMetalEnabled = true
             lensView.resumeDisplay()
        }
        
        if isEnlarged == enlarged {
             completion?(true)
             return
        }
        isEnlarged = enlarged
        
        let baseHeight: CGFloat = 56.0
        let baseWidth: CGFloat = LegacyLiquidLensView.baseWidth
        let scale: CGFloat = enlarged ? 1.2 : 1.0
        let newWidth = baseWidth * scale
        let newHeight = baseHeight * scale
        
        let targetTint: CGFloat = enlarged ? 0.0 : 0.05
        let targetBlur: CGFloat = enlarged ? 0.0 : 0.3
        let targetShadow: CGFloat = enlarged ? 1.0 : 0.0
        let targetRefraction: Float = enlarged ? -20.0 : 0.0
        let targetHighlight: Float = enlarged ? 0.6 : 0.0
        
        animateVisuals(targetTint: targetTint, targetBlur: targetBlur, targetShadow: targetShadow, targetRefraction: targetRefraction, targetHighlight: targetHighlight, duration: duration)
        


        let damping: CGFloat = enlarged ? 0.5 : 0.8
        
        UIView.animate(withDuration: duration, delay: 0, usingSpringWithDamping: damping, initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState], animations: {
            let center = self.lensView.center
            self.lensView.bounds = CGRect(origin: .zero, size: CGSize(width: newWidth, height: newHeight))
            self.lensView.center = center
            self.lensView.cornerRadius = newHeight / 2
            self.lensView.layoutIfNeeded()
        }, completion: { [weak self] finished in
             completion?(finished)
             if let strongSelf = self, !strongSelf.isEnlarged && finished {
                 strongSelf.lensView.isMetalEnabled = false
                 strongSelf.lensView.pauseDisplay()
             }
        })
    }
    
    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        switch gesture.state {
        case .began:
            panStartLocation = gesture.location(in: self)
            panStartValue = value
            animateThumb(enlarged: true)
            feedbackGenerator.prepare()
            
        case .changed:
            let translation = gesture.translation(in: self)
            // Fixed dimensions for calculation
            let paddingW: CGFloat = 8.0
            let baseWidth: CGFloat = LegacyLiquidLensView.baseWidth
            let availableWidth = bounds.width - (paddingW * 2) - baseWidth
            
            if availableWidth > 0 {
                let deltaValue = Float(translation.x / availableWidth)
                var newValue = panStartValue + deltaValue
                newValue = min(max(newValue, 0.0), 1.0)
                
                if newValue != value {
                    value = newValue
                    // No need to manually update position here, didSet triggers updateState -> animate
                    // But updateState usually animates, which might be laggy for pan.
                    // Let's optimize: directly set position during pan, only animate non-pan updates.
                    
                    updateState(animated: false, isPanning: true)
                }
            }
            
        case .ended, .cancelled:
            animateThumb(enlarged: false)
            updateState(animated: true)

            
        default:
            animateThumb(enlarged: false)
        }
    }
    


    


    private func updateState(animated: Bool, isPanning: Bool = false) {
        let paddingW: CGFloat = 8.0
        let baseWidth: CGFloat = LegacyLiquidLensView.baseWidth
        let availableWidth = bounds.width - (paddingW * 2) - baseWidth
        


        let targetX = paddingW + (availableWidth * CGFloat(value)) + (baseWidth / 2)
        let centerY = bounds.midY
        let targetCenterLocal = CGPoint(x: targetX, y: centerY)
        
        let updateBlock = {
            if let container = self.lensContainer {
                let centerInContainer = self.convert(targetCenterLocal, to: container)
                self.lensView.center = centerInContainer
            } else {
                self.lensView.center = targetCenterLocal
            }
        }
        
        if animated && !isPanning {
            UIView.animate(withDuration: 0.55, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0, options: [.beginFromCurrentState, .allowUserInteraction], animations: updateBlock, completion: nil)
        } else {
            updateBlock()
        }
    }
    
    private func animateVisuals(targetTint: CGFloat, targetBlur: CGFloat, targetShadow: CGFloat, targetRefraction: Float, targetHighlight: Float, duration: TimeInterval) {
        activeAnimationProxy?.stop()
        
        let startTint = lensView.tintOpacity
        // let startBlur = thumbView.blurIntensity
        let startShadow = lensView.shadowIntensity
        let startRefraction = lensView.refractionAmount
        let startHighlight = lensView.highlightIntensity
        
        proxyView.layer.removeAllAnimations()
        proxyView.alpha = 0
        
        UIView.animate(withDuration: duration, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
            self.proxyView.alpha = 1
        }
        
        activeAnimationProxy = AnimationProxy(update: { [weak self] in
            guard let self = self else { return }
            let fraction = self.proxyView.layer.presentation()?.opacity ?? 1.0

            let t = CGFloat(fraction)
            
            self.lensView.tintOpacity = startTint + (targetTint - startTint) * t
            self.lensView.shadowIntensity = startShadow + (targetShadow - startShadow) * t
            self.lensView.refractionAmount = startRefraction + (targetRefraction - startRefraction) * Float(t)
            self.lensView.highlightIntensity = startHighlight + (targetHighlight - startHighlight) * Float(t)
            
        }, completion: { [weak self] in
            self?.lensView.tintOpacity = targetTint
            self?.lensView.shadowIntensity = targetShadow
            self?.lensView.refractionAmount = targetRefraction
            self?.lensView.highlightIntensity = targetHighlight
            self?.activeAnimationProxy = nil
        })
    }
}
