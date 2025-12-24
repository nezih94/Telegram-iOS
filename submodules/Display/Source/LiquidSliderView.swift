import UIKit

public class LiquidSliderView: UIControl, UIGestureRecognizerDelegate {
    



    
    override public var intrinsicContentSize: CGSize {
        return CGSize(width: 200, height: 29)
    }

    public var value: Float = 0.0 {
        didSet {


            if value < 0.0 { value = 0.0 }
            if value > 1.0 { value = 1.0 }
            
            updateState(animated: true)
        }
    }
    
    public var snapToSteps: Int?
    
    public var isPanning: Bool {
        return self.gestureRecognizers?.contains(where: { $0 is UIPanGestureRecognizer && ($0.state == .began || $0.state == .changed) }) ?? false
    }
    
    public var minimumTrackTintColor: UIColor = .systemGreen {
        didSet {
            updateColors()
        }
    }
    
    public var maximumTrackTintColor: UIColor = .systemGray5 {
        didSet {
            updateColors()
        }
    }
    
    public var thumbColor: UIColor = .white {
        didSet {
        
        }
    }
    


    let thumbView = LegacyLiquidGlassView()
    


    public weak var targetView: UIView? {
        get { return thumbView.targetView }
        set { thumbView.targetView = newValue }
    }
    


    
    private let trackView = UIView()
    private let fillView = UIView()
    private let thumbPadding: CGFloat = 0.0
    var trackHeight: CGFloat = 6.0
    
    public weak var thumbContainer: UIView? {
        didSet {
            if let container = thumbContainer {
                if thumbView.superview != container {
                   container.addSubview(thumbView)
                }
            } else {
                if thumbView.superview != self {
                    self.addSubview(thumbView)
                }
            }


            updateState(animated: false)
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
  
    


    
    public init(frame: CGRect, thumbContainer: UIView?) {
        self.thumbContainer = thumbContainer
        super.init(frame: frame)
        setupUI()
        setupGestures()
    }
    
    override public init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
        setupGestures()
    }
    
    required public init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
        setupGestures()
    }
    


    
    override public func didMoveToSuperview() {
        super.didMoveToSuperview()
        if let container = thumbContainer, thumbView.superview != container {
            container.addSubview(thumbView)
        }
    }
    
    override public func removeFromSuperview() {
        super.removeFromSuperview()
        thumbView.removeFromSuperview()
    }
    


    
    private func setupUI() {


        if frame.size == .zero {
            frame.size = self.intrinsicContentSize
        }
        


        addSubview(trackView)
        trackView.isUserInteractionEnabled = false
        trackView.layer.cornerCurve = .continuous
        


        addSubview(fillView)
        fillView.isUserInteractionEnabled = false
        fillView.layer.cornerCurve = .continuous
        


        addSubview(proxyView)
        proxyView.isHidden = true
        proxyView.alpha = 0
        


        if let container = thumbContainer {
            container.addSubview(thumbView)
        } else {
            addSubview(thumbView)
        }
        
        thumbView.isUserInteractionEnabled = false 


        thumbView.cornerRadius = 100
        thumbView.refractionHeight = 8
        thumbView.refractionAmount = -20
        thumbView.pauseDisplay()
        thumbView.tintOpacity = 1
        thumbView.shadowOpacity = 0.25
        thumbView.shadowIntensity = 1.0
        thumbView.contentScale = 1.0
        
        self.disablesInteractiveTransitionGestureRecognizer = true
        
        updateColors()
    }
    
    private func setupGestures() {


        
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.delegate = self
        addGestureRecognizer(pan)
    }
    
    override public func layoutSubviews() {
        super.layoutSubviews()
        
        let centerY = bounds.midY
        


        trackView.frame = CGRect(x: 0, y: centerY - (trackHeight / 2), width: bounds.width, height: trackHeight)
        trackView.layer.cornerRadius = trackHeight / 2
        


        let fillWidth = bounds.width * CGFloat(value)
        fillView.frame = CGRect(x: 0, y: centerY - (trackHeight / 2), width: fillWidth, height: trackHeight)
        fillView.layer.cornerRadius = trackHeight / 2
        


        updateThumbFrame()
    }
    
    private func updateThumbFrame() {


        let paddingW: CGFloat = 0.0

        let baseHeight: CGFloat = 24.0
        let baseWidth: CGFloat = 36.0
        


        let scale: CGFloat = isEnlarged ? 1.5 : 1.0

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
            
            if let container = thumbContainer {
                let centerInContainer = self.convert(CGPoint(x: localFrame.midX, y: localFrame.midY), to: container)
                                thumbView.bounds = CGRect(origin: .zero, size: localFrame.size)
                                thumbView.center = centerInContainer
            } else {
                thumbView.bounds = CGRect(origin: .zero, size: localFrame.size)
                                thumbView.center = CGPoint(x: localFrame.midX, y: localFrame.midY)
            }
        }
        
        thumbView.cornerRadius = currentHeight / 2
        


        
        let thumbCenter: CGPoint
        if let container = thumbContainer {
            thumbCenter = container.convert(thumbView.center, to: self)
        } else {
            thumbCenter = thumbView.center
        }
        
        let visualValue = CGFloat(value)
        let transition: CGFloat = 0.15
        let halfThumb = baseWidth / 2
        var offset: CGFloat = 0
        
        if visualValue < transition {
             let p = visualValue / transition
             offset = -halfThumb * (1.0 - p)
        } else if visualValue > (1.0 - transition) {
             let p = (visualValue - (1.0 - transition)) / transition
             offset = halfThumb * p
        }
        
        let fillWidth = thumbCenter.x + offset
        fillView.frame = CGRect(x: 0, y: centerY - (trackHeight / 2), width: fillWidth, height: trackHeight)
    }
    
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        let location = touch.location(in: self)
        let thumbFrameLocal = self.convert(thumbView.bounds, from: thumbView)


        let hitFrame = thumbFrameLocal.insetBy(dx: -20, dy: -20)
        return hitFrame.contains(location)
    }



    
    override public func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)


                guard let touch = touches.first else { return }
                let location = touch.location(in: self)
                let thumbFrameLocal = self.convert(thumbView.bounds, from: thumbView)
                let hitFrame = thumbFrameLocal.insetBy(dx: -20, dy: -20)
                
                if hitFrame.contains(location) {
                    animateThumb(enlarged: true)
                    feedbackGenerator.prepare()
                }
    }
    
    override public func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)


        let isPanning = gestureRecognizers?.contains(where: { $0 is UIPanGestureRecognizer && ($0.state == .began || $0.state == .changed) }) ?? false
        
        if !isPanning && !isPulsing {
            animateThumb(enlarged: false)
        }
    }
    
    override public func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        
        let isPanning = gestureRecognizers?.contains(where: { $0 is UIPanGestureRecognizer && ($0.state == .began || $0.state == .changed) }) ?? false
        
        if !isPanning && !isPulsing {
            animateThumb(enlarged: false)
        }
    }
    
    private func animateThumb(enlarged: Bool, duration: TimeInterval = 0.5, completion: ((Bool) -> Void)? = nil) {
        if enlarged {
             thumbView.resumeDisplay()
        }
        
        if isEnlarged == enlarged {
             completion?(true)
             return
        }
        isEnlarged = enlarged
        
        let baseHeight: CGFloat = 24.0
        let baseWidth: CGFloat = 36.0
        let scale: CGFloat = enlarged ? 1.5 : 1.0
        let newWidth = baseWidth * scale
        let newHeight = baseHeight * scale
        
        let targetTint: CGFloat = enlarged ? 0.0 : 1.0
        let targetBlur: CGFloat = enlarged ? 0.0 : 0.3
        let targetShadow: CGFloat = enlarged ? 1.0 : 1.0
        
        animateVisuals(targetTint: targetTint, targetBlur: targetBlur, targetShadow: targetShadow, duration: duration)
        


        let damping: CGFloat = enlarged ? 0.5 : 0.8
        
        UIView.animate(withDuration: duration, delay: 0, usingSpringWithDamping: damping, initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState], animations: {
            let center = self.thumbView.center
            self.thumbView.bounds = CGRect(origin: .zero, size: CGSize(width: newWidth, height: newHeight))
            self.thumbView.center = center
            self.thumbView.cornerRadius = newHeight / 2
            self.thumbView.layoutIfNeeded()
        }, completion: { finished in
             completion?(finished)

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


            let paddingW: CGFloat = 0.0
            let baseWidth: CGFloat = 36.0
            let availableWidth = bounds.width - (paddingW * 2) - baseWidth
            
            if availableWidth > 0 {
                let deltaValue = Float(translation.x / availableWidth)
                var newValue = panStartValue + deltaValue
                newValue = min(max(newValue, 0.0), 1.0)
                
                if newValue != value {
                    value = newValue
                    sendActions(for: .valueChanged)

                }
            }
            
        case .ended, .cancelled:
            animateThumb(enlarged: false)
            
            if let steps = snapToSteps, steps > 1 {
                let stepSize = 1.0 / Float(steps - 1)
                let steppedValue = round(value / stepSize) * stepSize
                value = steppedValue
                sendActions(for: .valueChanged)
            }
            


            
        default:
            animateThumb(enlarged: false)
        }
    }
    


    


    private func updateState(animated: Bool, isPanning: Bool = false) {
        let paddingW: CGFloat = 0.0
        let baseWidth: CGFloat = 36.0
        let availableWidth = bounds.width - (paddingW * 2) - baseWidth
        


        let targetX = paddingW + (availableWidth * CGFloat(value)) + (baseWidth / 2)
        let centerY = bounds.midY
        let targetCenterLocal = CGPoint(x: targetX, y: centerY)
        
        let updateBlock = {
            if let container = self.thumbContainer {
                let centerInContainer = self.convert(targetCenterLocal, to: container)
                self.thumbView.center = centerInContainer
            } else {
                self.thumbView.center = targetCenterLocal
            }
            self.updateColors()
            


            
            let visualValue = CGFloat(self.value)
            let transition: CGFloat = 0.15
            let halfThumb = baseWidth / 2
            var offset: CGFloat = 0
            
            if visualValue < transition {
                 let p = visualValue / transition
                 offset = -halfThumb * (1.0 - p)
            } else if visualValue > (1.0 - transition) {
                 let p = (visualValue - (1.0 - transition)) / transition
                 offset = halfThumb * p
            }
            
            let fillWidth = targetX + offset
            self.fillView.frame = CGRect(x: 0, y: centerY - (self.trackHeight / 2), width: fillWidth, height: self.trackHeight)
        }
        
        if animated && !isPanning {
            UIView.animate(withDuration: 0.55, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0, options: [.beginFromCurrentState, .allowUserInteraction], animations: updateBlock, completion: nil)
        } else {
            updateBlock()
        }
    } 
    
    private func updateColors() {
        trackView.backgroundColor = maximumTrackTintColor
        fillView.backgroundColor = minimumTrackTintColor
    }
    
    private func animateVisuals(targetTint: CGFloat, targetBlur: CGFloat, targetShadow: CGFloat, duration: TimeInterval) {
        activeAnimationProxy?.stop()
        
        let startTint = thumbView.tintOpacity
        // let startBlur = thumbView.blurIntensity
        let startShadow = thumbView.shadowIntensity
        
        proxyView.layer.removeAllAnimations()
        proxyView.alpha = 0
        
        UIView.animate(withDuration: duration, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
            self.proxyView.alpha = 1
        }
        
        activeAnimationProxy = AnimationProxy(update: { [weak self] in
            guard let self = self else { return }
            let fraction = self.proxyView.layer.presentation()?.opacity ?? 1
            let t = CGFloat(fraction)
            
            self.thumbView.tintOpacity = startTint + (targetTint - startTint) * t
            self.thumbView.shadowIntensity = startShadow + (targetShadow - startShadow) * t
            
        }, completion: { [weak self] in
            self?.thumbView.tintOpacity = targetTint
            self?.thumbView.shadowIntensity = targetShadow
            self?.activeAnimationProxy = nil
        })
    }
}



private extension UIColor {
    static func interpolate(from color1: UIColor, to color2: UIColor, progress: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        
        color1.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        color2.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        
        let p = min(max(progress, 0), 1)
        
        return UIColor(
            red: r1 + (r2 - r1) * p,
            green: g1 + (g2 - g1) * p,
            blue: b1 + (b2 - b1) * p,
            alpha: a1 + (a2 - a1) * p
        )
    }
}
