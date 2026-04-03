//
//  GameScene.swift
//  edt-space-invade
//
//  Created by Edward Thompson on 3/28/26.
//

import SpriteKit

// MARK: - Physics Categories

struct PhysicsCategory {
    static let none: UInt32         = 0
    static let player: UInt32       = 1 << 0  // 1
    static let playerBullet: UInt32 = 1 << 1  // 2
    static let invader: UInt32      = 1 << 2  // 4
    static let invaderBullet: UInt32 = 1 << 3 // 8
    static let shield: UInt32       = 1 << 4  // 16
}

// MARK: - Invader Type

enum InvaderType: Int {
    case squid = 0   // top row, worth 30 points
    case crab = 1    // middle rows, worth 20 points
    case octopus = 2 // bottom rows, worth 10 points

    var points: Int {
        switch self {
        case .squid: return 30
        case .crab: return 20
        case .octopus: return 10
        }
    }

    var color: UIColor {
        switch self {
        case .squid: return UIColor(red: 1.0, green: 0.3, blue: 0.3, alpha: 1.0)
        case .crab: return UIColor(red: 1.0, green: 0.9, blue: 0.2, alpha: 1.0)
        case .octopus: return UIColor(red: 0.3, green: 0.9, blue: 1.0, alpha: 1.0)
        }
    }
}

// MARK: - GameScene

class GameScene: SKScene, SKPhysicsContactDelegate {

    // MARK: - Game State

    private var player: SKNode!
    private var score = 0
    private var lives = 3
    private var wave = 1
    private var gameOver = false

    // MARK: - HUD

    private var scoreLabel: SKLabelNode!
    private var livesLabel: SKLabelNode!

    // MARK: - Invader Movement

    private var invaderDirection: CGFloat = 1.0 // 1 = right, -1 = left
    private var invaderMoveInterval: TimeInterval = 0.8
    private var lastInvaderMoveTime: TimeInterval = 0
    private let invaderStepX: CGFloat = 16
    private let invaderDropY: CGFloat = 24

    // MARK: - Invader Firing

    private var lastInvaderFireTime: TimeInterval = 0
    private var invaderFireInterval: TimeInterval = 1.2

    // MARK: - Player Firing

    private var lastFireTime: TimeInterval = 0
    private let fireRateLimit: TimeInterval = 0.3

    // MARK: - Touch Tracking

    private weak var movementTouch: UITouch?
    private var touchStartLocation: CGPoint = .zero
    private var playerStartX: CGFloat = 0

    // MARK: - Timing

    private var lastUpdateTime: TimeInterval = 0

    // MARK: - Layout Constants

    private let invaderRows = 5
    private let invaderCols = 8
    private let invaderSpacingX: CGFloat = 56
    private let invaderSpacingY: CGFloat = 48

    // MARK: - Scene Lifecycle

    override func didMove(to view: SKView) {
        backgroundColor = .black
        physicsWorld.gravity = .zero
        physicsWorld.contactDelegate = self
        view.isMultipleTouchEnabled = true

        setupHUD()
        setupPlayer()
        setupInvaders()
        setupShields()
    }

    // MARK: - Setup

    private func setupHUD() {
        scoreLabel = SKLabelNode(fontNamed: "Courier-Bold")
        scoreLabel.text = "SCORE: 0"
        scoreLabel.fontSize = 28
        scoreLabel.fontColor = .white
        scoreLabel.horizontalAlignmentMode = .left
        scoreLabel.position = CGPoint(x: 20, y: size.height - 50)
        scoreLabel.zPosition = 10
        addChild(scoreLabel)

        livesLabel = SKLabelNode(fontNamed: "Courier-Bold")
        livesLabel.text = "LIVES: \(lives)"
        livesLabel.fontSize = 28
        livesLabel.fontColor = .white
        livesLabel.horizontalAlignmentMode = .right
        livesLabel.position = CGPoint(x: size.width - 20, y: size.height - 50)
        livesLabel.zPosition = 10
        addChild(livesLabel)

        let waveLabel = SKLabelNode(fontNamed: "Courier-Bold")
        waveLabel.text = "WAVE \(wave)"
        waveLabel.fontSize = 28
        waveLabel.fontColor = .white
        waveLabel.horizontalAlignmentMode = .center
        waveLabel.position = CGPoint(x: size.width / 2, y: size.height - 50)
        waveLabel.zPosition = 10
        waveLabel.name = "waveLabel"
        addChild(waveLabel)
    }

    private func setupPlayer() {
        let path = CGMutablePath()
        // Ship body
        path.addRect(CGRect(x: -20, y: -8, width: 40, height: 14))
        // Cannon turret
        path.addRect(CGRect(x: -4, y: 6, width: 8, height: 10))
        // Left wing
        path.addRect(CGRect(x: -26, y: -14, width: 10, height: 10))
        // Right wing
        path.addRect(CGRect(x: 16, y: -14, width: 10, height: 10))

        let shape = SKShapeNode(path: path)
        shape.fillColor = .green
        shape.strokeColor = .green
        shape.lineWidth = 0
        shape.name = "player"
        shape.position = CGPoint(x: size.width / 2, y: 80)
        shape.zPosition = 5

        shape.physicsBody = SKPhysicsBody(rectangleOf: CGSize(width: 52, height: 28))
        shape.physicsBody?.isDynamic = false
        shape.physicsBody?.categoryBitMask = PhysicsCategory.player
        shape.physicsBody?.contactTestBitMask = PhysicsCategory.invaderBullet | PhysicsCategory.invader
        shape.physicsBody?.collisionBitMask = PhysicsCategory.none

        player = shape
        addChild(player)
    }

    private func setupInvaders() {
        let totalWidth = CGFloat(invaderCols - 1) * invaderSpacingX
        let startX = (size.width - totalWidth) / 2
        let startY = size.height - 130

        for row in 0..<invaderRows {
            let type: InvaderType
            switch row {
            case 0: type = .squid
            case 1, 2: type = .crab
            default: type = .octopus
            }

            for col in 0..<invaderCols {
                let invader = createInvader(type: type)
                invader.position = CGPoint(
                    x: startX + CGFloat(col) * invaderSpacingX,
                    y: startY - CGFloat(row) * invaderSpacingY
                )
                addChild(invader)
            }
        }
    }

    private func createInvader(type: InvaderType) -> SKNode {
        let path = CGMutablePath()
        let s: CGFloat = 3 // pixel scale

        switch type {
        case .squid:
            // Compact squid shape
            path.addRect(CGRect(x: -1*s, y: 3*s, width: 2*s, height: 1*s))
            path.addRect(CGRect(x: -2*s, y: 2*s, width: 4*s, height: 1*s))
            path.addRect(CGRect(x: -3*s, y: 1*s, width: 6*s, height: 1*s))
            path.addRect(CGRect(x: -4*s, y: 0*s, width: 8*s, height: 1*s))
            path.addRect(CGRect(x: -4*s, y: -1*s, width: 2*s, height: 1*s))
            path.addRect(CGRect(x: -1*s, y: -1*s, width: 2*s, height: 1*s))
            path.addRect(CGRect(x: 2*s, y: -1*s, width: 2*s, height: 1*s))
            path.addRect(CGRect(x: -3*s, y: -2*s, width: 2*s, height: 1*s))
            path.addRect(CGRect(x: 1*s, y: -2*s, width: 2*s, height: 1*s))

        case .crab:
            // Wider crab shape
            path.addRect(CGRect(x: -3*s, y: 2*s, width: 6*s, height: 1*s))
            path.addRect(CGRect(x: -5*s, y: 1*s, width: 10*s, height: 1*s))
            path.addRect(CGRect(x: -5*s, y: 0*s, width: 3*s, height: 1*s))
            path.addRect(CGRect(x: -1*s, y: 0*s, width: 2*s, height: 1*s))
            path.addRect(CGRect(x: 2*s, y: 0*s, width: 3*s, height: 1*s))
            path.addRect(CGRect(x: -5*s, y: -1*s, width: 10*s, height: 1*s))
            path.addRect(CGRect(x: -5*s, y: -2*s, width: 2*s, height: 1*s))
            path.addRect(CGRect(x: -2*s, y: -2*s, width: 1*s, height: 1*s))
            path.addRect(CGRect(x: 1*s, y: -2*s, width: 1*s, height: 1*s))
            path.addRect(CGRect(x: 3*s, y: -2*s, width: 2*s, height: 1*s))

        case .octopus:
            // Wide octopus shape
            path.addRect(CGRect(x: -2*s, y: 3*s, width: 4*s, height: 1*s))
            path.addRect(CGRect(x: -4*s, y: 2*s, width: 8*s, height: 1*s))
            path.addRect(CGRect(x: -5*s, y: 1*s, width: 10*s, height: 1*s))
            path.addRect(CGRect(x: -5*s, y: 0*s, width: 3*s, height: 1*s))
            path.addRect(CGRect(x: -1*s, y: 0*s, width: 2*s, height: 1*s))
            path.addRect(CGRect(x: 2*s, y: 0*s, width: 3*s, height: 1*s))
            path.addRect(CGRect(x: -5*s, y: -1*s, width: 10*s, height: 1*s))
            path.addRect(CGRect(x: -5*s, y: -2*s, width: 2*s, height: 1*s))
            path.addRect(CGRect(x: -2*s, y: -2*s, width: 4*s, height: 1*s))
            path.addRect(CGRect(x: 3*s, y: -2*s, width: 2*s, height: 1*s))
        }

        let shape = SKShapeNode(path: path)
        shape.fillColor = type.color
        shape.strokeColor = type.color
        shape.lineWidth = 0
        shape.name = "invader"
        shape.zPosition = 5

        shape.userData = NSMutableDictionary()
        shape.userData?["points"] = type.points

        shape.physicsBody = SKPhysicsBody(rectangleOf: CGSize(width: 30, height: 20))
        shape.physicsBody?.isDynamic = false
        shape.physicsBody?.categoryBitMask = PhysicsCategory.invader
        shape.physicsBody?.contactTestBitMask = PhysicsCategory.playerBullet
        shape.physicsBody?.collisionBitMask = PhysicsCategory.none

        return shape
    }

    private func setupShields() {
        let shieldCount = 4
        let spacing = size.width / CGFloat(shieldCount + 1)
        let shieldY: CGFloat = 160

        for i in 0..<shieldCount {
            let x = spacing * CGFloat(i + 1)
            createShield(at: CGPoint(x: x, y: shieldY))
        }
    }

    private func createShield(at position: CGPoint) {
        let blockSize: CGFloat = 6
        let pattern: [[Int]] = [
            [0, 0, 1, 1, 1, 1, 1, 1, 0, 0],
            [0, 1, 1, 1, 1, 1, 1, 1, 1, 0],
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
            [1, 1, 1, 0, 0, 0, 0, 1, 1, 1],
            [1, 1, 0, 0, 0, 0, 0, 0, 1, 1],
        ]

        let totalWidth = CGFloat(pattern[0].count) * blockSize
        let totalHeight = CGFloat(pattern.count) * blockSize

        for (rowIdx, row) in pattern.enumerated() {
            for (colIdx, val) in row.enumerated() {
                guard val == 1 else { continue }

                let block = SKSpriteNode(color: .green, size: CGSize(width: blockSize, height: blockSize))
                block.position = CGPoint(
                    x: position.x - totalWidth / 2 + CGFloat(colIdx) * blockSize + blockSize / 2,
                    y: position.y + totalHeight / 2 - CGFloat(rowIdx) * blockSize - blockSize / 2
                )
                block.name = "shield"
                block.zPosition = 3

                block.physicsBody = SKPhysicsBody(rectangleOf: block.size)
                block.physicsBody?.isDynamic = false
                block.physicsBody?.categoryBitMask = PhysicsCategory.shield
                block.physicsBody?.contactTestBitMask = PhysicsCategory.playerBullet | PhysicsCategory.invaderBullet | PhysicsCategory.invader
                block.physicsBody?.collisionBitMask = PhysicsCategory.none

                addChild(block)
            }
        }
    }

    // MARK: - Touch Handling

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if gameOver {
            restartGame()
            return
        }

        for touch in touches {
            if movementTouch == nil {
                // First finger: start tracking for movement
                movementTouch = touch
                touchStartLocation = touch.location(in: self)
                playerStartX = player.position.x
            } else {
                // Additional finger: fire
                fireBullet()
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !gameOver else { return }

        for touch in touches {
            if touch === movementTouch {
                let currentX = touch.location(in: self).x
                let deltaX = currentX - touchStartLocation.x
                let newX = playerStartX + deltaX
                player.position.x = max(30, min(size.width - 30, newX))
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if touch === movementTouch {
                // If the finger barely moved, treat it as a tap to fire
                let endLocation = touch.location(in: self)
                let distance = hypot(endLocation.x - touchStartLocation.x,
                                     endLocation.y - touchStartLocation.y)
                if distance < 12 {
                    fireBullet()
                }
                movementTouch = nil
            }
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if touch === movementTouch {
                movementTouch = nil
            }
        }
    }

    // MARK: - Player Firing

    private func fireBullet() {
        let now = CACurrentMediaTime()
        guard now - lastFireTime >= fireRateLimit else { return }
        lastFireTime = now

        let bullet = SKSpriteNode(color: .white, size: CGSize(width: 3, height: 14))
        bullet.position = CGPoint(x: player.position.x, y: player.position.y + 22)
        bullet.name = "playerBullet"
        bullet.zPosition = 4

        bullet.physicsBody = SKPhysicsBody(rectangleOf: bullet.size)
        bullet.physicsBody?.isDynamic = true
        bullet.physicsBody?.categoryBitMask = PhysicsCategory.playerBullet
        bullet.physicsBody?.contactTestBitMask = PhysicsCategory.invader | PhysicsCategory.shield
        bullet.physicsBody?.collisionBitMask = PhysicsCategory.none
        bullet.physicsBody?.affectedByGravity = false
        bullet.physicsBody?.velocity = CGVector(dx: 0, dy: 600)

        addChild(bullet)
    }

    // MARK: - Invader Firing

    private func invaderFireBullet() {
        // Collect all invaders grouped by approximate column
        var columnBottomInvaders: [Int: SKNode] = [:]
        enumerateChildNodes(withName: "invader") { node, _ in
            let colKey = Int(round(node.position.x / self.invaderSpacingX))
            if let existing = columnBottomInvaders[colKey] {
                if node.position.y < existing.position.y {
                    columnBottomInvaders[colKey] = node
                }
            } else {
                columnBottomInvaders[colKey] = node
            }
        }

        let shooters = Array(columnBottomInvaders.values)
        guard let shooter = shooters.randomElement() else { return }

        let bullet = SKSpriteNode(color: .red, size: CGSize(width: 3, height: 14))
        bullet.position = CGPoint(x: shooter.position.x, y: shooter.position.y - 18)
        bullet.name = "invaderBullet"
        bullet.zPosition = 4

        bullet.physicsBody = SKPhysicsBody(rectangleOf: bullet.size)
        bullet.physicsBody?.isDynamic = true
        bullet.physicsBody?.categoryBitMask = PhysicsCategory.invaderBullet
        bullet.physicsBody?.contactTestBitMask = PhysicsCategory.player | PhysicsCategory.shield
        bullet.physicsBody?.collisionBitMask = PhysicsCategory.none
        bullet.physicsBody?.affectedByGravity = false
        bullet.physicsBody?.velocity = CGVector(dx: 0, dy: -350)

        addChild(bullet)
    }

    // MARK: - Invader Movement

    private func moveInvaders() {
        var shouldReverse = false
        let edgeMargin: CGFloat = 30

        // Check if any invader would go past the edge
        enumerateChildNodes(withName: "invader") { node, stop in
            let futureX = node.position.x + self.invaderStepX * self.invaderDirection
            if futureX <= edgeMargin || futureX >= self.size.width - edgeMargin {
                shouldReverse = true
                stop.pointee = true
            }
        }

        if shouldReverse {
            // Drop down and reverse direction
            invaderDirection *= -1
            enumerateChildNodes(withName: "invader") { node, _ in
                node.position.y -= self.invaderDropY
            }
            // Check if any invader reached the player's level
            enumerateChildNodes(withName: "invader") { node, _ in
                if node.position.y <= 110 {
                    self.triggerGameOver()
                }
            }
        } else {
            enumerateChildNodes(withName: "invader") { node, _ in
                node.position.x += self.invaderStepX * self.invaderDirection
            }
        }
    }

    // MARK: - Update Loop

    override func update(_ currentTime: TimeInterval) {
        if lastUpdateTime == 0 {
            lastUpdateTime = currentTime
            lastInvaderMoveTime = currentTime
            lastInvaderFireTime = currentTime
        }
        lastUpdateTime = currentTime

        guard !gameOver else { return }

        // Move invaders on a timer
        if currentTime - lastInvaderMoveTime >= invaderMoveInterval {
            moveInvaders()
            lastInvaderMoveTime = currentTime
        }

        // Invader firing
        if currentTime - lastInvaderFireTime >= invaderFireInterval {
            invaderFireBullet()
            lastInvaderFireTime = currentTime
        }

        // Clean up off-screen bullets
        enumerateChildNodes(withName: "playerBullet") { node, _ in
            if node.position.y > self.size.height + 20 {
                node.removeFromParent()
            }
        }
        enumerateChildNodes(withName: "invaderBullet") { node, _ in
            if node.position.y < -20 {
                node.removeFromParent()
            }
        }

        // Check for wave clear
        var invaderCount = 0
        enumerateChildNodes(withName: "invader") { _, _ in
            invaderCount += 1
        }
        if invaderCount == 0 {
            startNextWave()
        }
    }

    // MARK: - Physics Contact

    func didBegin(_ contact: SKPhysicsContact) {
        // Order bodies so firstBody has the lower category bitmask
        let firstBody: SKPhysicsBody
        let secondBody: SKPhysicsBody
        if contact.bodyA.categoryBitMask < contact.bodyB.categoryBitMask {
            firstBody = contact.bodyA
            secondBody = contact.bodyB
        } else {
            firstBody = contact.bodyB
            secondBody = contact.bodyA
        }

        let categories = firstBody.categoryBitMask | secondBody.categoryBitMask

        // Player bullet (2) hits invader (4) -> 6
        if categories == PhysicsCategory.playerBullet | PhysicsCategory.invader {
            handleBulletHitInvader(bullet: firstBody.node, invader: secondBody.node)
        }

        // Player (1) hit by invader bullet (8) -> 9
        if categories == PhysicsCategory.player | PhysicsCategory.invaderBullet {
            handlePlayerHit(bullet: firstBody.categoryBitMask == PhysicsCategory.invaderBullet ? firstBody.node : secondBody.node)
        }

        // Player bullet (2) hits shield (16) -> 18
        if categories == PhysicsCategory.playerBullet | PhysicsCategory.shield {
            firstBody.node?.removeFromParent()
            secondBody.node?.removeFromParent()
        }

        // Invader bullet (8) hits shield (16) -> 24
        if categories == PhysicsCategory.invaderBullet | PhysicsCategory.shield {
            firstBody.node?.removeFromParent()
            secondBody.node?.removeFromParent()
        }

        // Invader (4) hits shield (16) -> 20
        if categories == PhysicsCategory.invader | PhysicsCategory.shield {
            // Invaders destroy shields they touch
            secondBody.node?.removeFromParent()
        }

        // Player (1) collides with invader (4) -> 5
        if categories == PhysicsCategory.player | PhysicsCategory.invader {
            triggerGameOver()
        }
    }

    private func handleBulletHitInvader(bullet: SKNode?, invader: SKNode?) {
        guard let bullet = bullet, let invader = invader else { return }

        // Explosion flash
        let flash = SKSpriteNode(color: .white, size: CGSize(width: 36, height: 24))
        flash.position = invader.position
        flash.zPosition = 10
        addChild(flash)
        flash.run(SKAction.sequence([
            SKAction.wait(forDuration: 0.05),
            SKAction.fadeOut(withDuration: 0.15),
            SKAction.removeFromParent()
        ]))

        let points = invader.userData?["points"] as? Int ?? 10
        score += points
        scoreLabel.text = "SCORE: \(score)"

        bullet.removeFromParent()
        invader.removeFromParent()

        // Speed up remaining invaders as their numbers thin
        var remaining = 0
        enumerateChildNodes(withName: "invader") { _, _ in remaining += 1 }
        let total = invaderRows * invaderCols
        if total > 0 {
            let fraction = Double(remaining) / Double(total)
            invaderMoveInterval = max(0.05, 0.8 * fraction)
        }
    }

    private func handlePlayerHit(bullet: SKNode?) {
        bullet?.removeFromParent()

        lives -= 1
        livesLabel.text = "LIVES: \(lives)"

        // Flash the player
        let blink = SKAction.sequence([
            SKAction.fadeAlpha(to: 0.1, duration: 0.08),
            SKAction.fadeAlpha(to: 1.0, duration: 0.08)
        ])
        player.run(SKAction.repeat(blink, count: 4))

        if lives <= 0 {
            triggerGameOver()
        }
    }

    // MARK: - Game State Management

    private func triggerGameOver() {
        guard !gameOver else { return }
        gameOver = true

        // Clear all bullets
        enumerateChildNodes(withName: "playerBullet") { n, _ in n.removeFromParent() }
        enumerateChildNodes(withName: "invaderBullet") { n, _ in n.removeFromParent() }

        let gameOverLabel = SKLabelNode(fontNamed: "Courier-Bold")
        gameOverLabel.text = "GAME OVER"
        gameOverLabel.fontSize = 64
        gameOverLabel.fontColor = .red
        gameOverLabel.position = CGPoint(x: size.width / 2, y: size.height / 2 + 20)
        gameOverLabel.zPosition = 20
        addChild(gameOverLabel)

        let finalScore = SKLabelNode(fontNamed: "Courier-Bold")
        finalScore.text = "SCORE: \(score)"
        finalScore.fontSize = 36
        finalScore.fontColor = .white
        finalScore.position = CGPoint(x: size.width / 2, y: size.height / 2 - 40)
        finalScore.zPosition = 20
        addChild(finalScore)

        let tapLabel = SKLabelNode(fontNamed: "Courier")
        tapLabel.text = "TAP TO RESTART"
        tapLabel.fontSize = 24
        tapLabel.fontColor = .white
        tapLabel.position = CGPoint(x: size.width / 2, y: size.height / 2 - 90)
        tapLabel.zPosition = 20
        tapLabel.run(SKAction.repeatForever(SKAction.sequence([
            SKAction.fadeAlpha(to: 0.2, duration: 0.5),
            SKAction.fadeAlpha(to: 1.0, duration: 0.5)
        ])))
        addChild(tapLabel)
    }

    private func restartGame() {
        removeAllChildren()
        removeAllActions()

        score = 0
        lives = 3
        wave = 1
        gameOver = false
        invaderMoveInterval = 0.8
        invaderDirection = 1.0
        invaderFireInterval = 1.2
        lastUpdateTime = 0
        lastInvaderMoveTime = 0
        lastInvaderFireTime = 0
        lastFireTime = 0
        movementTouch = nil

        setupHUD()
        setupPlayer()
        setupInvaders()
        setupShields()
    }

    private func startNextWave() {
        wave += 1
        // Each wave gets faster and fires more frequently
        invaderMoveInterval = max(0.15, 0.8 - Double(wave - 1) * 0.08)
        invaderFireInterval = max(0.4, 1.2 - Double(wave - 1) * 0.1)
        invaderDirection = 1.0

        if let waveLabel = childNode(withName: "waveLabel") as? SKLabelNode {
            waveLabel.text = "WAVE \(wave)"
        }

        // Wave announcement
        let announcement = SKLabelNode(fontNamed: "Courier-Bold")
        announcement.text = "WAVE \(wave)"
        announcement.fontSize = 52
        announcement.fontColor = .yellow
        announcement.position = CGPoint(x: size.width / 2, y: size.height / 2)
        announcement.zPosition = 20
        addChild(announcement)
        announcement.run(SKAction.sequence([
            SKAction.wait(forDuration: 1.5),
            SKAction.fadeOut(withDuration: 0.5),
            SKAction.removeFromParent()
        ]))

        setupInvaders()
    }
}
