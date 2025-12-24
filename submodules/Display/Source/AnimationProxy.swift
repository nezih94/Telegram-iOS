//
//  AnimationProxy.swift
//  Telegram
//
//  Created by Nezih Yılmaz on 25.12.2025.
//

import UIKit

class AnimationProxy: NSObject {
    private var displayLink: CADisplayLink?
    private let updateBlock: () -> Void
    private let completionBlock: () -> Void
    
    init(update: @escaping () -> Void, completion: @escaping () -> Void) {
        self.updateBlock = update
        self.completionBlock = completion
        super.init()
        start()
    }
    
    private func start() {
        displayLink = CADisplayLink(target: self, selector: #selector(tick))
        displayLink?.add(to: .main, forMode: .common)
    }
    
    @objc private func tick() {
        updateBlock()
    }
    
    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        completionBlock()
    }
}