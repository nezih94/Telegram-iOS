import UIKit
import MetalKit
import QuartzCore




struct Vertex {
    var position: SIMD4<Float>
    var textureCoordinate: SIMD2<Float>
}

struct Uniforms {
    var size: SIMD2<Float>
    var offset: SIMD2<Float>
    var textureSize: SIMD2<Float>
    var cornerRadii: SIMD4<Float>
    var refractionHeight: Float
    var refractionAmount: Float
    var depthEffect: Float
    var chromaticAberration: Float
    var highlightAngle: Float
    var highlightFalloff: Float
    var highlightIntensity: Float
}






class LiquidGlassCache {
    static let shared = LiquidGlassCache()
    


    private var cache: [ObjectIdentifier: (timestamp: CFTimeInterval, image: CGImage)] = [:]
    
    private let lock = NSLock()
    


    func getSnapshot(for view: UIView) -> CGImage? {
        let id = ObjectIdentifier(view)
        let now = CACurrentMediaTime()
        
        lock.lock()


        if let entry = cache[id], (now - entry.timestamp) < 0.016 {
            lock.unlock()
            return entry.image
        }
        lock.unlock()
        


        let format = UIGraphicsImageRendererFormat()
        format.scale = view.traitCollection.displayScale
        format.opaque = false
        
        let renderer = UIGraphicsImageRenderer(bounds: view.bounds, format: format)
        
        var image: UIImage?
        


        let renderBlock = {
            image = renderer.image { _ in
                view.drawHierarchy(in: view.bounds, afterScreenUpdates: false)
            }
        }
        
        if Thread.isMainThread {
            renderBlock()
        } else {
            DispatchQueue.main.sync(execute: renderBlock)
        }
        
        guard let cgImage = image?.cgImage else { return nil }
        


        lock.lock()
        cache[id] = (timestamp: now, image: cgImage)
        lock.unlock()
        
        return cgImage
    }
}




public class LegacyLiquidGlassView: UIView, MTKViewDelegate {
    


    


    public weak var targetView: UIView?
    


    public var useSharedCache: Bool = false
    


    private var padding: CGFloat = 0 { didSet { updateUniforms() }}
    


    public var refractionHeight: Float = 20 { didSet { updateUniforms() } }
    public var refractionAmount: Float = -40 { didSet { updateUniforms() } }
    public var depthEffect: Float = 1.0 { didSet { updateUniforms() } }
    public var chromaticAberration: Float = 1 { didSet { updateUniforms() } }
    public var highlightAngle: Float = Float.pi / 3.0 { didSet { updateUniforms() } }
    public var highlightFalloff: Float = 1 { didSet { updateUniforms() } }
    public var highlightIntensity: Float = 0.5 { didSet { updateUniforms() } }
    public var cornerRadius: CGFloat = 50 {
        didSet {
            updateVisualEffects()
            updateUniforms()
        }
    }
    
    public var maxShadowRadius : CGFloat = 20.0 { didSet { updateVisualEffects() } }
    public var shadowOpacity: CGFloat = 0.15 { didSet { updateVisualEffects() } }
    
    private var effectiveCornerRadius: CGFloat {
        return min(cornerRadius, bounds.height / 2)
    }
    
    private func updateVisualEffects() {
        let radius = effectiveCornerRadius
        layer.cornerRadius = radius
        mtkView?.layer.cornerRadius = radius
        blurView?.layer.cornerRadius = radius
        tintOverlayView?.layer.cornerRadius = radius
        


        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: radius).cgPath
    }
    


    public var textureScale: CGFloat = 1.0 {
        didSet {


            createIntermediateTexture(size: bounds.size)
            updateUniforms()
        }
    }



    public var isMetalEnabled: Bool = true {
        didSet {
            if isMetalEnabled {
                if mtkView?.superview == nil {
                    addSubview(mtkView)
                    sendSubviewToBack(mtkView)
                    refreshDisplay()
                }
            } else {
                mtkView?.removeFromSuperview()
            }
        }
    }


    public var tintOpacity: CGFloat = 0.0 {
        didSet {
            updateTintOpacity()
        }
    }
    


    public var contentScale: CGFloat = 1.0
    


    public var blurStyle: UIBlurEffect.Style? = .systemUltraThinMaterial {
        didSet {
            updateBlurEffect()
        }
    }
    


    public var blurIntensity: CGFloat = 0.00 {
        didSet {
            animator?.fractionComplete = blurIntensity
        }
    }



    public var preferredFramesPerSecond: Int {
        get { return mtkView?.preferredFramesPerSecond ?? 60 }
        set { mtkView?.preferredFramesPerSecond = newValue }
    }



    public var isPaused: Bool {
        get { return mtkView?.isPaused ?? false }
        set { mtkView?.isPaused = newValue }
    }
    


    private var mtkView: MTKView!
    private var blurView: UIVisualEffectView?
    private var tintOverlayView: UIView?
    private var animator: UIViewPropertyAnimator?
    private var device: MTLDevice!
    private var commandQueue: MTLCommandQueue!
    private var pipelineState: MTLRenderPipelineState!
    private var highlightPipelineState: MTLRenderPipelineState!
    private var vertexBuffer: MTLBuffer!
    


    private var pixelBuffer: UnsafeMutableRawPointer?
    private var bitmapContext: CGContext?
    private var intermediateTextures: [MTLTexture?] = [nil, nil, nil]
    private var maxInFlightBuffers = 3
    private var currentBufferIndex = 0
    private var inFlightSemaphore = DispatchSemaphore(value: 3)
    
    private var uniforms = Uniforms(
        size: .zero,
        offset: .zero,
        textureSize: .zero,
        cornerRadii: .zero,
        refractionHeight: 100.0,
        refractionAmount: -40.0,
        depthEffect: 1.0,
        chromaticAberration: 0.5,
        highlightAngle: 0.0,
        highlightFalloff: 1.0,
        highlightIntensity: 0.6
    )
    
    private var lastFrameTime: CFTimeInterval = 0
    private var lastCenter: CGPoint?
    private var warmUpFrames: Int = 0
    


    public override init(frame: CGRect) {
        super.init(frame: frame)
        setupMetal()
        setupUI()
        updateUniforms()
    }
    
    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupMetal()
        setupUI()
        updateUniforms()
    }
    
    deinit {
        if let animator = animator, animator.state == .active {
            animator.stopAnimation(true)
            animator.finishAnimation(at: .current)
        }
        if let pixelBuffer = pixelBuffer {
            free(pixelBuffer)
        }
    }
    


    public var shadowIntensity: CGFloat = 1.0 {
        didSet {
            layer.shadowRadius = shadowIntensity * maxShadowRadius
            layer.shadowOpacity = Float(shadowIntensity * shadowOpacity)
        }
    }

    private func setupUI() {
        layer.cornerRadius = cornerRadius
        clipsToBounds = false
        


        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = Float(shadowIntensity * shadowOpacity)
        layer.shadowOffset = CGSize(width: 0, height: 10)
        layer.shadowRadius = shadowIntensity * maxShadowRadius
    
        self.tintColor = .white
        
        setupTintOverlay()
        updateBlurEffect()
    }
    
    private func setupTintOverlay() {
        let overlay = UIView(frame: bounds)
        overlay.isUserInteractionEnabled = false
        overlay.backgroundColor = tintColor.withAlphaComponent(tintOpacity)
        overlay.layer.cornerRadius = cornerRadius
        addSubview(overlay)
        tintOverlayView = overlay
    }
    
    private func updateTintOpacity() {
        tintOverlayView?.backgroundColor = tintColor.withAlphaComponent(tintOpacity)
    }
    
    public override func tintColorDidChange() {
        super.tintColorDidChange()
        tintOverlayView?.backgroundColor = tintColor.withAlphaComponent(tintOpacity)
    }
    
    private func updateBlurEffect() {
        if let animator = animator {
            if animator.state == .active {
                animator.stopAnimation(true)
            }
            if animator.state == .stopped {
                animator.finishAnimation(at: .current)
            }
        }
        animator = nil
        
        blurView?.removeFromSuperview()
        blurView = nil
        
        guard let style = blurStyle else { return }
        
        let view = UIVisualEffectView(effect: nil)
        view.frame = bounds
        view.layer.cornerRadius = cornerRadius
        view.clipsToBounds = true
        view.isUserInteractionEnabled = false
        


        if let mtkView = self.mtkView {
            insertSubview(view, aboveSubview: mtkView)
        } else {
            addSubview(view)
        }
        blurView = view
        


        let effect = UIBlurEffect(style: style)
        animator = UIViewPropertyAnimator(duration: 1.0, curve: .linear) {
            view.effect = effect
        }
        animator?.fractionComplete = blurIntensity
        animator?.pauseAnimation()
    }
    
    private var lastLayoutSize: CGSize = .zero
     
    public override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            updateBlurEffect()
        }
    }
    
    public override func layoutSubviews() {
        super.layoutSubviews()
        mtkView.frame = bounds
        blurView?.frame = bounds
        tintOverlayView?.frame = bounds
        


        updateVisualEffects()
        
        refreshDisplay()
        


            if bounds.size != lastLayoutSize {
                lastLayoutSize = bounds.size
                
                let newPadding = bounds.width * 0.1
                padding = newPadding
                
                createIntermediateTexture(size: bounds.size)
                updateVertexBuffer()
                updateUniforms()
            }
    }
    
    private func updateUniforms() {
        let scale = Float(traitCollection.displayScale * textureScale)
        
        let width = Float(bounds.width) * scale
        let height = Float(bounds.height) * scale
        let size = SIMD2<Float>(width, height)
        


        let currentTexture = intermediateTextures[currentBufferIndex]
        let textureW = Float(currentTexture?.width ?? 1)
        let textureH = Float(currentTexture?.height ?? 1)
        let textureSize = SIMD2<Float>(textureW, textureH)
        
        let offset = SIMD2<Float>(Float(-padding) * scale, Float(-padding) * scale)
        
        let cornerRad = Float(effectiveCornerRadius) * scale
        let radii = SIMD4<Float>(cornerRad, cornerRad, cornerRad, cornerRad)
        
        uniforms.size = size
        uniforms.offset = offset
        uniforms.textureSize = textureSize
        uniforms.cornerRadii = radii
        uniforms.refractionHeight = refractionHeight * scale
        uniforms.refractionAmount = refractionAmount * scale
        uniforms.depthEffect = depthEffect
        uniforms.chromaticAberration = chromaticAberration
        uniforms.highlightAngle = highlightAngle
        uniforms.highlightFalloff = highlightFalloff
        uniforms.highlightIntensity = highlightIntensity
    }
    


    private func setupMetal() {
        guard let device = MTLCreateSystemDefaultDevice() else { return }
        self.device = device
        self.commandQueue = device.makeCommandQueue()
        


        mtkView = MTKView(frame: bounds, device: device)
        mtkView.delegate = self
        mtkView.framebufferOnly = false
        mtkView.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        mtkView.backgroundColor = .clear
        


        mtkView.isUserInteractionEnabled = false
        mtkView.isOpaque = false
        


        mtkView.layer.cornerRadius = cornerRadius
        mtkView.layer.masksToBounds = true
        


        mtkView.preferredFramesPerSecond = 60
        mtkView.isPaused = true
        mtkView.enableSetNeedsDisplay = true
        
        if isMetalEnabled {
            addSubview(mtkView)
            sendSubviewToBack(mtkView)
        }
        


        var library: MTLLibrary?
        let bundle = Bundle(for: LegacyLiquidGlassView.self)
        if let url = bundle.url(forResource: "DisplayBundle", withExtension: "bundle"),
           let resourceBundle = Bundle(url: url) {
            library = try? device.makeDefaultLibrary(bundle: resourceBundle)
        } else {
            library = device.makeDefaultLibrary()
        }
        
        let vertexFunction = library?.makeFunction(name: "vertex_passthrough")
        let fragmentFunction = library?.makeFunction(name: "fragment_liquid_glass")
        
        let pipelineDescriptor = MTLRenderPipelineDescriptor()
        pipelineDescriptor.vertexFunction = vertexFunction
        pipelineDescriptor.fragmentFunction = fragmentFunction
        pipelineDescriptor.colorAttachments[0].pixelFormat = mtkView.colorPixelFormat
        


        pipelineDescriptor.colorAttachments[0].isBlendingEnabled = true
        pipelineDescriptor.colorAttachments[0].rgbBlendOperation = .add
        pipelineDescriptor.colorAttachments[0].alphaBlendOperation = .add
        pipelineDescriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        pipelineDescriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        pipelineDescriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        pipelineDescriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        
        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: pipelineDescriptor)
        } catch {
            print("Failed to create pipeline state: \(error)")
        }
        


        let highlightFunction = library?.makeFunction(name: "fragment_highlight")
        let highlightPipelineDescriptor = MTLRenderPipelineDescriptor()
        highlightPipelineDescriptor.vertexFunction = vertexFunction
        highlightPipelineDescriptor.fragmentFunction = highlightFunction
        highlightPipelineDescriptor.colorAttachments[0].pixelFormat = mtkView.colorPixelFormat
        


        highlightPipelineDescriptor.colorAttachments[0].isBlendingEnabled = true
        highlightPipelineDescriptor.colorAttachments[0].rgbBlendOperation = .add
        highlightPipelineDescriptor.colorAttachments[0].alphaBlendOperation = .add
        highlightPipelineDescriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        highlightPipelineDescriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        highlightPipelineDescriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        highlightPipelineDescriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        
        do {
            highlightPipelineState = try device.makeRenderPipelineState(descriptor: highlightPipelineDescriptor)
        } catch {
            print("Failed to create highlight pipeline state: \(error)")
        }
        


        updateVertexBuffer()
    }
    
    private func updateVertexBuffer() {
        let w = bounds.width
        let h = bounds.height
        let totalW = w + 2 * padding
        let totalH = h + 2 * padding
        
        guard totalW > 0, totalH > 0 else { return }
        
        let uStart = Float(padding / totalW)
        let uEnd = Float((padding + w) / totalW)
        let vTop = Float(padding / totalH)
        let vBottom = Float((padding + h) / totalH)
        
        let vertices = [
            Vertex(position: SIMD4<Float>(-1, -1, 0, 1), textureCoordinate: SIMD2<Float>(uStart, vBottom)), // Bottom-Left
            Vertex(position: SIMD4<Float>( 1, -1, 0, 1), textureCoordinate: SIMD2<Float>(uEnd, vBottom)),   // Bottom-Right
            Vertex(position: SIMD4<Float>(-1,  1, 0, 1), textureCoordinate: SIMD2<Float>(uStart, vTop)),    // Top-Left
            Vertex(position: SIMD4<Float>(-1,  1, 0, 1), textureCoordinate: SIMD2<Float>(uStart, vTop)),    // Top-Left
            Vertex(position: SIMD4<Float>( 1, -1, 0, 1), textureCoordinate: SIMD2<Float>(uEnd, vBottom)),   // Bottom-Right
            Vertex(position: SIMD4<Float>( 1,  1, 0, 1), textureCoordinate: SIMD2<Float>(uEnd, vTop))       // Top-Right
        ]
        
        vertexBuffer = device.makeBuffer(bytes: vertices, length: vertices.count * MemoryLayout<Vertex>.stride, options: [])
    }
    
    private func createIntermediateTexture(size: CGSize) {
        let scale = traitCollection.displayScale * textureScale
        let paddedWidth = size.width + 2 * padding
        let paddedHeight = size.height + 2 * padding
        
        let widthPx = Int(paddedWidth * scale)
        let heightPx = Int(paddedHeight * scale)
        guard widthPx > 0, heightPx > 0 else { return }
        
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * widthPx
        let totalBytes = heightPx * bytesPerRow
        


        if pixelBuffer != nil {
            free(pixelBuffer)
        }
        pixelBuffer = calloc(1, totalBytes)
        
        let colorSpace = CGColorSpaceCreateDeviceRGB()


        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        
        guard let ctx = CGContext(data: pixelBuffer,
                                  width: widthPx,
                                  height: heightPx,
                                  bitsPerComponent: 8,
                                  bytesPerRow: bytesPerRow,
                                  space: colorSpace,
                                  bitmapInfo: bitmapInfo) else { return }
        
        bitmapContext = ctx
        


        ctx.translateBy(x: 0, y: CGFloat(heightPx))
        ctx.scaleBy(x: scale, y: -scale)
        
        let textureDescriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: widthPx, height: heightPx, mipmapped: false)
        textureDescriptor.usage = [.shaderRead, .shaderWrite]
        


        for i in 0..<maxInFlightBuffers {
            intermediateTextures[i] = device.makeTexture(descriptor: textureDescriptor)
        }
    }
    



    public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        createIntermediateTexture(size: bounds.size)
        updateUniforms()
    }
    
    public func draw(in view: MTKView) {


        _ = inFlightSemaphore.wait(timeout: DispatchTime.distantFuture)
        
        guard let drawable = view.currentDrawable,
              let renderPassDescriptor = view.currentRenderPassDescriptor,
              let pipelineState = pipelineState,
              let currentTexture = intermediateTextures[currentBufferIndex],
              let targetView = targetView,
              let context = bitmapContext,
              let buffer = pixelBuffer,
              let commandBuffer = commandQueue.makeCommandBuffer() else {
            inFlightSemaphore.signal()
            return
        }
        


        


        let totalBytes = currentTexture.height * (currentTexture.width * 4)
        memset(buffer, 0, totalBytes)
        
        UIGraphicsPushContext(context)
        context.saveGState()
        


        let paddedBounds = self.bounds.insetBy(dx: -padding, dy: -padding)
        let currentTime = CACurrentMediaTime()
        let dt = (lastFrameTime == 0) ? 0.016 : (currentTime - lastFrameTime)
        lastFrameTime = currentTime
        
        if warmUpFrames < 5 {
            warmUpFrames += 1
            lastCenter = nil
        }
        
        let centerInTarget: CGPoint
        let currentVisualCenter: CGPoint
        
        if let superview = self.superview {
            let presentationLayer = self.layer.presentation() ?? self.layer
            let frame = presentationLayer.frame
            currentVisualCenter = CGPoint(x: frame.midX, y: frame.midY)
            centerInTarget = superview.convert(currentVisualCenter, to: targetView)
        } else {
            let centerLocal = CGPoint(x: paddedBounds.midX, y: paddedBounds.midY)
            currentVisualCenter = centerLocal
            centerInTarget = self.convert(centerLocal, to: targetView)
        }
        


        if let last = lastCenter, dt > 0 {
             let dx = currentVisualCenter.x - last.x
             let dy = currentVisualCenter.y - last.y
             let dist = sqrt(dx*dx + dy*dy)
             if dist > 0.1 {
                 let angle = atan2(dy, dx)
                 let sensitivity: CGFloat = 0.02
                 let maxStretch: CGFloat = 0.3
                 let stretch = min(dist * sensitivity, maxStretch)
                 let scaleX = 1.0 + stretch
                 let scaleY = 1.0 / scaleX
                 let t = CGAffineTransform.identity
                     .rotated(by: angle)
                     .scaledBy(x: scaleX, y: scaleY)
                     .rotated(by: -angle)
                 DispatchQueue.main.async {
                     UIView.animate(withDuration: 0.1, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction], animations: {
                         self.transform = t
                     }, completion: nil)
                 }
             } else {
                 DispatchQueue.main.async {
                     if self.transform != .identity {
                        UIView.animate(withDuration: 0.2, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction], animations: {
                            self.transform = .identity
                        }, completion: nil)
                     }
                 }
             }
        }
        lastCenter = currentVisualCenter
        


        
        let centerBuffer = CGPoint(x: paddedBounds.width / 2.0, y: paddedBounds.height / 2.0)



        context.translateBy(x: centerBuffer.x, y: centerBuffer.y)


        context.scaleBy(x: contentScale, y: contentScale)


        context.translateBy(x: -centerInTarget.x, y: -centerInTarget.y)
        


        


        if useSharedCache, let cachedImage = LiquidGlassCache.shared.getSnapshot(for: targetView) {


            context.saveGState()
            context.translateBy(x: 0, y: targetView.bounds.height)
            context.scaleBy(x: 1.0, y: -1.0)
            


            context.draw(cachedImage, in: CGRect(origin: .zero, size: targetView.bounds.size))
            context.restoreGState()
        } else {


            targetView.drawHierarchy(in: targetView.bounds, afterScreenUpdates: false)
        }
        
        context.restoreGState()
        UIGraphicsPopContext()
        


        
        let region = MTLRegionMake2D(0, 0, currentTexture.width, currentTexture.height)
        let bytesPerRow = currentTexture.width * 4
        currentTexture.replace(region: region, mipmapLevel: 0, withBytes: buffer, bytesPerRow: bytesPerRow)
        


        
        guard let renderEncoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDescriptor) else {
            inFlightSemaphore.signal()
            return
        }
        
        renderEncoder.setRenderPipelineState(pipelineState)
        renderEncoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        
        renderEncoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
        
        renderEncoder.setFragmentTexture(currentTexture, index: 0)
        
        renderEncoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        


        if let highlightPipelineState = highlightPipelineState {
            renderEncoder.setRenderPipelineState(highlightPipelineState)


            renderEncoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
            renderEncoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        }
        
        renderEncoder.endEncoding()
        
        commandBuffer.addCompletedHandler { [weak self] _ in
            self?.inFlightSemaphore.signal()
        }
        
        commandBuffer.present(drawable)
        commandBuffer.commit()
    
        currentBufferIndex = (currentBufferIndex + 1) % maxInFlightBuffers
    }
    
    public func resumeDisplay(fps: Int = 60){
        isPaused = false
        preferredFramesPerSecond = fps
    }
    
    public func pauseDisplay(){
        isPaused = true
    }
    
    public func refreshDisplay(){
        DispatchQueue.main.async {
            self.mtkView.setNeedsDisplay()
        }
    }
}
