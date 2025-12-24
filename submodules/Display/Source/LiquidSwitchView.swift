import UIKit
import UIKitRuntimeUtils

public class LiquidSwitchView: UIControl {
    


    
    override public var intrinsicContentSize: CGSize {
        return CGSize(width: 62, height: 28)
    }

    public var isOn: Bool = false {
        didSet {
            updateState(animated: true)
        }
    }
    
    public var onTintColor: UIColor = .systemGreen {
        didSet {
            updateColors()
        }
    }
    
    public var offTintColor: UIColor = .systemGray5 {
        didSet {
            updateColors()
        }
    }
    
    public var thumbColor: UIColor = .white {
        didSet {
        
        }
    }
    


    let thumbView = LegacyLiquidGlassView()
    
    // Icon view
    private let iconView = UIImageView()
    
    public var icon: UIImage? {
        didSet {
            iconView.image = icon
            iconView.isHidden = (icon == nil)
            layoutIcon()
        }
    }
    
    /// Proxy to set the target view for the liquid effect
    /// Proxy to set the target view for the liquid effect
    public weak var targetView: UIView? {
        get { return thumbView.targetView }
        set { thumbView.targetView = newValue }
    }
    


    
    private let trackView = UIView()
    private let thumbPadding: CGFloat = 2.0
    public weak var thumbContainer: UIView? {
        didSet {
             if let container = thumbContainer, thumbView.superview != container {
                 thumbView.removeFromSuperview()
                 container.addSubview(thumbView)
             }
        }
    }
    


    private var panStartLocation: CGPoint = .zero
    private var panStartThumbX: CGFloat = 0
    private var isEnlarged: Bool = false
    private var shouldPulse: Bool = false
    private var shouldWait: Bool = true
    private var isPulsing: Bool = false
    private var touchStartTime: Date?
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
        
        // Track View
        addSubview(trackView) // Defaults to frame layout
        trackView.isUserInteractionEnabled = false
        trackView.layer.cornerCurve = .continuous
        


        addSubview(proxyView)
        proxyView.isHidden = true
        proxyView.alpha = 0
        


        if let container = thumbContainer {
            container.addSubview(thumbView)
        } else {
            addSubview(thumbView)
        }
        
        thumbView.isUserInteractionEnabled = false

        thumbView.cornerRadius = 50
        thumbView.refractionHeight = 5
        thumbView.refractionAmount = -30
        thumbView.pauseDisplay()
        thumbView.tintOpacity = 1
        thumbView.blurIntensity = 0.01
        thumbView.shadowIntensity = 0.0
        thumbView.contentScale = 0.80
        
        self.disablesInteractiveTransitionGestureRecognizer = true
        
        
        
        updateColors()
        
        thumbView.addSubview(iconView)
        iconView.contentMode = .center
        iconView.isHidden = true
    }
    
    private func layoutIcon() {
        iconView.frame = thumbView.bounds
    }
    
    private func setupGestures() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        addGestureRecognizer(tap)
        
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        addGestureRecognizer(pan)
    }
    
    override public func layoutSubviews() {
        super.layoutSubviews()
        
        trackView.frame = bounds
        trackView.layer.cornerRadius = bounds.height / 2
        
        updateThumbFrame()
    }
    
    private func updateThumbFrame() {
        let baseHeight = bounds.height - (thumbPadding * 2)
        let baseWidth = baseHeight * 1.5

        let scale: CGFloat = isEnlarged ? 1.8 : 1.0
        let currentWidth = baseWidth * scale
        let currentHeight = baseHeight * scale
        
        let centerY = bounds.midY
        
        let isPanning = gestureRecognizers?.contains(where: { $0 is UIPanGestureRecognizer && ($0.state == .began || $0.state == .changed) }) ?? false
        
        
        
        
        if !isPanning {
            
            let targetX: CGFloat
            if isOn {
                targetX = bounds.width - thumbPadding - baseWidth/2
            } else {
                targetX = thumbPadding + baseWidth/2
            }
            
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
        layoutIcon()
    }

    override public func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        animateThumb(enlarged: true)
        touchStartTime = Date()
        feedbackGenerator.prepare()
    }
    
    override public func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        let isPanning = gestureRecognizers?.contains(where: { $0 is UIPanGestureRecognizer && ($0.state == .began || $0.state == .changed) }) ?? false
        
        if !isPanning && !isPulsing {
            animateThumb(enlarged: false)
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self = self else { return }
            let isPanning = self.gestureRecognizers?.contains(where: { $0 is UIPanGestureRecognizer && ($0.state == .began || ($0.state == .changed)) }) ?? false
            if !isPanning && !self.isPulsing {
               
            }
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
        

        
        let baseHeight = bounds.height - (thumbPadding * 2)
        let baseWidth = baseHeight * 1.5
        let scale: CGFloat = enlarged ? 1.5 : 1.0
        let newWidth = baseWidth * scale
        let newHeight = baseHeight * scale

        let targetTint: CGFloat = enlarged ? 0.0 : 1.0
        let targetBlur: CGFloat = enlarged ? 0.0 : 0.3
        let targetShadow: CGFloat = enlarged ? 1.0 : 0.0
        
        animateVisuals(targetTint: targetTint, targetBlur: targetBlur, targetShadow: targetShadow, duration: duration)
        
        UIView.animate(withDuration: duration, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState], animations: {
            let center = self.thumbView.center
            self.thumbView.bounds = CGRect(origin: .zero, size: CGSize(width: newWidth, height: newHeight))
            self.thumbView.center = center
            self.thumbView.cornerRadius = newHeight / 2
            self.thumbView.layoutIfNeeded()
        }, completion: { [weak self] finished in
             completion?(finished)
             if let strongSelf = self, !strongSelf.isEnlarged && finished {
                 strongSelf.thumbView.pauseDisplay()
             }
        })
    }
    
    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        let duration = Date().timeIntervalSince(touchStartTime ?? Date())
        let shouldWait = duration < 0.15
        
        if isOn {
            setOn(false, animated: true, pulse: true, shouldWait: shouldWait)
        } else {
            setOn(true, animated: true, pulse: true, shouldWait: shouldWait)
        }
        sendActions(for: .valueChanged)
        impactGenerator.impactOccurred()
    }
    
    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        switch gesture.state {
        case .began:
            panStartLocation = gesture.location(in: self)

            if let container = thumbContainer {
                let centerInLocal = container.convert(thumbView.center, to: self)
                panStartThumbX = centerInLocal.x
            } else {
                panStartThumbX = thumbView.center.x
            }
            
            feedbackGenerator.prepare()
            
        case .changed:
            let translation = gesture.translation(in: self)
            let newCenterX = panStartThumbX + translation.x

            let baseHeight = bounds.height - (thumbPadding * 2)
            let baseWidth = baseHeight * 1.5
            let halfThumbW = baseWidth / 2
            let minCenterX = thumbPadding + halfThumbW
            let maxCenterX = bounds.width - thumbPadding - halfThumbW
            let clampedCenterX = min(max(newCenterX, minCenterX), maxCenterX)

            let centerY = bounds.midY
            let targetCenterLocal = CGPoint(x: clampedCenterX, y: centerY)

            UIView.animate(withDuration: 0.55, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0, options: [.beginFromCurrentState, .allowUserInteraction], animations: {
                if let container = self.thumbContainer {
                    let centerInContainer = self.convert(targetCenterLocal, to: container)
                    self.thumbView.center = centerInContainer
                } else {
                    self.thumbView.center = targetCenterLocal
                }
            })

            let trackW = bounds.width

            let currentLeft = clampedCenterX - halfThumbW
            let currentRight = clampedCenterX + halfThumbW
            let threshold: CGFloat = 2.0
            
            if currentRight >= trackW - thumbPadding - threshold {

                if trackView.backgroundColor != onTintColor {
                    UIView.animate(withDuration: 0.3) {
                        self.trackView.backgroundColor = self.onTintColor
                    }
                    feedbackGenerator.selectionChanged()
                }
            } else if currentLeft <= thumbPadding + threshold {

                if trackView.backgroundColor != offTintColor {
                    UIView.animate(withDuration: 0.3) {
                        self.trackView.backgroundColor = self.offTintColor
                    }
                    feedbackGenerator.selectionChanged()
                }
            }
            
        case .ended, .cancelled:
            animateThumb(enlarged: false)

            let currentCenterX: CGFloat
            if let container = thumbContainer {
                let centerInLocal = container.convert(thumbView.center, to: self)
                currentCenterX = centerInLocal.x
            } else {
                currentCenterX = thumbView.center.x
            }

            
            let halfTrack = bounds.width / 2
            let shouldBeOn = currentCenterX > halfTrack
            
            let valueChanged = (shouldBeOn != isOn)
            
            if valueChanged {
                isOn = shouldBeOn
                sendActions(for: .valueChanged)
            } else {
                updateState(animated: true)
            }
            
        default:
            animateThumb(enlarged: false)
        }
    }

    
    public func setOn(_ on: Bool, animated: Bool) {
        setOn(on, animated: animated, pulse: false)
    }
    
    func setOn(_ on: Bool, animated: Bool, pulse: Bool, shouldWait: Bool = true) {
        shouldPulse = pulse
        self.shouldWait = shouldWait
        if isOn != on {
            isOn = on
        } else {
        
            updateState(animated: animated)
        }
        shouldPulse = false
        self.shouldWait = true
    }
    
    private func updateState(animated: Bool) {
        let baseHeight = bounds.height - (thumbPadding * 2)
        let baseWidth = baseHeight * 1.5
        let halfThumbW = baseWidth / 2
        let targetCenterX: CGFloat
        if isOn {
            targetCenterX = bounds.width - thumbPadding - halfThumbW
        } else {
            targetCenterX = thumbPadding + halfThumbW
        }
        
        let centerY = bounds.midY
        let targetCenterLocal = CGPoint(x: targetCenterX, y: centerY)
        
        let animations = {
            if let container = self.thumbContainer {
                let centerInContainer = self.convert(targetCenterLocal, to: container)
                self.thumbView.center = centerInContainer
            } else {
                self.thumbView.center = targetCenterLocal
            }
            self.updateColors()
        }
        
        let completion: (Bool) -> Void = {_ in
        }
        
        if animated {
            if shouldPulse {
                isPulsing = true

                animateThumb(enlarged: true, duration: 0.5) { [weak self] _ in
                    
                    let shrinkBlock = {
                        self?.animateThumb(enlarged: false, duration: 0.5) { _ in
                             self?.isPulsing = false
                        }
                    }
                    
                    if self?.shouldWait == true {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            shrinkBlock()
                        }
                    } else {
                        shrinkBlock()
                    }
                }
            } else {

                animateThumb(enlarged: false)
            }
            
            UIView.animate(withDuration: 0.55, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0, options: [.beginFromCurrentState, .allowUserInteraction], animations: animations, completion: completion)
        } else {
            animations()
            animateThumb(enlarged: false)
            completion(true)
        }
    }
    
    private func updateColors() {
        trackView.backgroundColor = isOn ? onTintColor : offTintColor
    }
    
    private func animateVisuals(targetTint: CGFloat, targetBlur: CGFloat, targetShadow: CGFloat, duration: TimeInterval) {
        activeAnimationProxy?.stop()
        
        let startTint = thumbView.tintOpacity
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
