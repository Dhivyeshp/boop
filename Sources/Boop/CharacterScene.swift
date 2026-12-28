import BoopCore
import SceneKit

/// The 3D Boop: a soft pearl gumdrop with an antenna and a laptop.
/// One unit is about the radius of its body.
@MainActor
final class CharacterScene {
    let scene = SCNScene()
    private let body = SCNNode()
    private let blob = SCNNode()
    private let face = SCNNode()
    private let antenna = SCNNode()
    private var openEyes: [SCNNode] = []
    private var happyEyes: [SCNNode] = []
    private var sleepyEyes: [SCNNode] = []
    private var arms: [SCNNode] = []
    private var smile = SCNNode()
    private var openMouth = SCNNode()

    init() {
        scene.background.contents = NSColor.clear
        addLights()
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 26
        camera.position = SCNVector3(0, 0.9, 7.6)
        camera.look(at: SCNVector3(0, 0.12, 0))
        camera.name = "camera"
        scene.rootNode.addChildNode(camera)
        scene.rootNode.addChildNode(body)
        build()
    }

    var camera: SCNNode? { scene.rootNode.childNode(withName: "camera", recursively: false) }

    // MARK: Building

    /// The body is a gumdrop: round, and a little wider at the bottom.
    private enum Shape {
        static let height = 1.12

        static func radius(at slope: Double) -> Double { pow(max(cos(slope), 0), 0.8) * (1.04 - 0.13 * sin(slope)) }

        /// A place on the surface: `turn` to the side, `y` up from the middle.
        static func point(turn: Double, y: Double, out: Double = 0) -> SCNVector3 {
            let r = radius(at: asin(y / height)) + out
            return SCNVector3(sin(turn) * r, y, cos(turn) * r)
        }
    }

    private func build() {
        body.eulerAngles.y = -0.3
        body.addChildNode(blob)
        // The blob squashes toward its feet, not its middle.
        blob.pivot = SCNMatrix4MakeTranslation(0, -Shape.height, 0)
        blob.position.y = -Shape.height
        let pearl = Self.matte(NSColor(srgbRed: 0.93, green: 0.9, blue: 0.86, alpha: 1), roughness: 0.42)
        blob.addChildNode(SCNNode(geometry: Self.gumdrop(pearl)))
        blob.addChildNode(face)
        buildFace()
        buildAntenna(pearl)
        for side in [-1.0, 1.0] {
            body.addChildNode(Self.ball(0.3, pearl, at: (side * 0.52, -1.06, 0.62), scale: (1, 0.62, 1.25), turn: side * 0.3))
            let arm = SCNNode()
            arm.position = SCNVector3(side * 0.9, -0.42, 0.35)
            let paw = SCNNode(geometry: SCNCapsule(capRadius: 0.17, height: 0.82))
            paw.geometry?.materials = [pearl]
            paw.position = SCNVector3(-side * 0.09, -0.14, 0.34)
            paw.eulerAngles = SCNVector3(1.95, 0, side * 0.32)
            arm.addChildNode(paw)
            body.addChildNode(arm)
            arms.append(arm)
        }
        buildLaptop()
    }

    private func buildFace() {
        let ink = Self.matte(NSColor(white: 0.035, alpha: 1), roughness: 0.12)
        let blush = Self.matte(NSColor(srgbRed: 0.9, green: 0.62, blue: 0.56, alpha: 1), roughness: 0.7)
        for side in [-1.0, 1.0] {
            let eye = SCNNode()
            eye.position = Shape.point(turn: side * 0.36, y: 0.3, out: -0.02)
            eye.eulerAngles = SCNVector3(-0.12, side * 0.36, 0)
            eye.addChildNode(Self.ball(0.165, ink, at: (0, 0, 0), scale: (1, 1.6, 0.5)))
            eye.addChildNode(Self.ball(0.05, Self.glow, at: (-0.045, 0.12, 0.062), scale: (1, 1.2, 0.5)))
            eye.addChildNode(Self.ball(0.024, Self.glow, at: (0.05, -0.09, 0.072), scale: (1, 1, 0.5)))
            face.addChildNode(eye)
            openEyes.append(eye)
            for isHappy in [true, false] {
                let arc = Self.arc(width: 0.36, bend: isHappy ? 0.2 : -0.16, thickness: 0.085, ink)
                arc.position = Shape.point(turn: side * 0.36, y: isHappy ? 0.22 : 0.3, out: 0.015)
                arc.eulerAngles = SCNVector3(-0.12, side * 0.36, 0)
                face.addChildNode(arc)
                if isHappy { happyEyes.append(arc) } else { sleepyEyes.append(arc) }
            }
            let cheek = Self.ball(0.14, blush, at: (0, 0, 0), scale: (1, 0.62, 0.12), turn: side * 0.68)
            cheek.position = Shape.point(turn: side * 0.68, y: 0.02, out: -0.002)
            face.addChildNode(cheek)
        }
        smile = Self.arc(width: 0.26, bend: -0.12, thickness: 0.06, ink)
        smile.position = Shape.point(turn: 0, y: 0.08, out: 0.012)
        openMouth = Self.ball(0.1, Self.matte(NSColor(srgbRed: 0.3, green: 0.12, blue: 0.12, alpha: 1)), at: (0, 0, 0))
        openMouth.position = Shape.point(turn: 0, y: 0.03, out: -0.005)
        face.addChildNode(smile)
        face.addChildNode(openMouth)
    }

    private func buildAntenna(_ pearl: SCNMaterial) {
        antenna.position = SCNVector3(0, Shape.height - 0.05, 0)
        let stem = SCNNode(geometry: SCNCapsule(capRadius: 0.05, height: 0.42))
        stem.geometry?.materials = [pearl]
        stem.position = SCNVector3(0.03, 0.17, 0)
        stem.eulerAngles.z = -0.16
        antenna.addChildNode(stem)
        antenna.addChildNode(Self.ball(0.15, Self.matte(NSColor(srgbRed: 0.88, green: 0.6, blue: 0.4, alpha: 1), roughness: 0.3), at: (0.07, 0.42, 0)))
        blob.addChildNode(antenna)
    }

    private func buildLaptop() {
        let metal = Self.matte(NSColor(white: 0.5, alpha: 1), roughness: 0.38)
        metal.metalness.contents = 0.5
        let laptop = SCNNode()
        laptop.position = SCNVector3(0, -0.98, 1.5)
        let base = SCNNode(geometry: SCNBox(width: 1.35, height: 0.06, length: 0.8, chamferRadius: 0.03))
        base.geometry?.materials = [metal]
        laptop.addChildNode(base)
        let lid = SCNNode(geometry: SCNBox(width: 1.35, height: 0.78, length: 0.05, chamferRadius: 0.025))
        lid.geometry?.materials = [metal]
        lid.position = SCNVector3(0, 0.36, 0.5)
        lid.eulerAngles.x = 0.28
        // Boop's own face for a logo.
        let mark = Self.matte(NSColor(white: 0.97, alpha: 1), roughness: 0.3)
        for x in [-0.09, 0.09] {
            let eye = SCNNode(geometry: SCNCapsule(capRadius: 0.028, height: 0.12))
            eye.geometry?.materials = [mark]
            eye.position = SCNVector3(x, 0.03, 0.02)
            lid.addChildNode(eye)
        }
        let grin = Self.arc(width: 0.12, bend: -0.05, thickness: 0.03, mark)
        grin.position = SCNVector3(0, -0.06, 0.03)
        lid.addChildNode(grin)
        laptop.addChildNode(lid)
        body.addChildNode(laptop)
    }

    private func addLights() {
        func light(_ type: SCNLight.LightType, _ intensity: CGFloat, _ color: NSColor, from place: SCNVector3) {
            let node = SCNNode()
            node.light = SCNLight()
            node.light?.type = type
            node.light?.intensity = intensity
            node.light?.color = color
            node.position = place
            node.look(at: SCNVector3(0, 0, 0))
            if type == .directional && place.z > 0 && place.y > 4 {
                node.light?.castsShadow = true
                node.light?.shadowMode = .deferred
                node.light?.shadowRadius = 9
                node.light?.shadowSampleCount = 32
                node.light?.shadowBias = 6
                node.light?.shadowMapSize = CGSize(width: 1024, height: 1024)
                node.light?.shadowColor = NSColor.black.withAlphaComponent(0.4)
                node.light?.orthographicScale = 4
            }
            scene.rootNode.addChildNode(node)
        }
        light(.directional, 950, NSColor(red: 1, green: 0.96, blue: 0.9, alpha: 1), from: SCNVector3(-4, 6, 7))
        light(.directional, 700, NSColor(red: 0.75, green: 0.86, blue: 1, alpha: 1), from: SCNVector3(5, 3, -5)) // an edge of light behind
        light(.directional, 200, NSColor(red: 0.8, green: 0.88, blue: 1, alpha: 1), from: SCNVector3(5, 0, 5))
        light(.ambient, 330, .white, from: SCNVector3(0, 0, 1))
    }

    // MARK: Acting

    struct Pose: Equatable {
        var mood = Mood.awake
        var gaze = CGPoint.zero
        var isBlinking = false
        var isHopping = false
        var isTilted = false
    }

    func take(_ pose: Pose, animated: Bool) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration = !animated ? 0 : pose.isBlinking ? 0.06 : pose.isHopping ? 0.14 : 0.3
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        let mood = pose.mood
        let isSmiling = [.happy, .proud, .grooving, .booped].contains(mood), isSleepy = [.asleep, .yawning].contains(mood)
        openEyes.forEach {
            $0.isHidden = isSmiling || isSleepy
            $0.scale = SCNVector3(1, pose.isBlinking ? 0.08 : mood == .tired ? 0.5 : 1, 1)
        }
        happyEyes.forEach { $0.isHidden = !isSmiling }
        sleepyEyes.forEach { $0.isHidden = !isSleepy }
        openMouth.isHidden = ![.yawning, .booped, .grooving].contains(mood)
        openMouth.scale = mood == .yawning ? SCNVector3(1.1, 1.5, 0.35) : SCNVector3(0.85, 1, 0.35)
        smile.isHidden = !openMouth.isHidden
        smile.scale = SCNVector3(mood == .proud ? 1.45 : 1, mood == .tired ? -1 : mood == .proud ? 1.4 : 1, 1)
        // The body is round, so turning the face slides it over the surface.
        let looks = !isSleepy && mood != .booped
        face.eulerAngles.y = looks ? pose.gaze.x * 0.3 : 0
        face.position.y = looks ? pose.gaze.y * 0.07 : isSleepy ? -0.06 : 0
        blob.eulerAngles.z = pose.isTilted ? -0.14 : mood == .asleep ? 0.08 : 0
        blob.scale = mood == .booped ? SCNVector3(1.12, 0.78, 1.12) : pose.isHopping ? SCNVector3(0.95, 1.07, 0.95) : SCNVector3(1, 1, 1)
        antenna.eulerAngles.z = mood == .tired || isSleepy ? -0.9 : pose.isTilted ? 0.35 : 0
        body.position.y = pose.isHopping ? 0.2 : 0
        SCNTransaction.commit()
    }

    /// Breathing and typing, or dancing. Stops where it is when not `on`.
    func liven(_ on: Bool, mood: Mood) {
        for node in arms + [body] { node.removeAllActions() }
        body.eulerAngles.z = 0
        body.scale = SCNVector3(1, 1, 1)
        guard on else { return }
        let breath = mood == .asleep ? 2.2 : 1.5
        let breathe = SCNAction.customAction(duration: breath * 2) { node, time in
            let swell = 0.012 * sin(time / CGFloat(breath) * CGFloat.pi)
            node.scale = SCNVector3(1 - swell, 1 + swell, 1 - swell)
        }
        body.runAction(.repeatForever(breathe))
        if mood == .grooving {
            let sway = SCNAction.customAction(duration: 2.2) { node, time in
                node.eulerAngles.z = 0.09 * sin(time / 2.2 * 2 * CGFloat.pi)
                node.position.y = 0.07 * abs(sin(time / 2.2 * 4 * CGFloat.pi))
            }
            body.runAction(.repeatForever(sway))
        } else if mood == .awake || mood == .tired {
            for (index, arm) in arms.enumerated() {
                let tap = SCNAction.sequence([.rotateTo(x: -0.05, y: 0, z: 0, duration: 0.09), .rotateTo(x: 0, y: 0, z: 0, duration: 0.09)])
                // Bursts of typing with a pause to think.
                arm.runAction(.repeatForever(.sequence([.wait(duration: 0.1 * Double(index)), .repeat(tap, count: 7), .wait(duration: 1.6, withRange: 1)])))
            }
        }
    }

    // MARK: Parts

    private static func matte(_ color: NSColor, roughness: Double = 0.6) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = color
        material.roughness.contents = roughness
        material.metalness.contents = 0.0
        return material
    }

    private static let glow: SCNMaterial = {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = NSColor.white
        return material
    }()

    private static func ball(_ radius: Double, _ material: SCNMaterial, at place: (Double, Double, Double),
                             scale: (Double, Double, Double) = (1, 1, 1), turn: Double = 0) -> SCNNode {
        let sphere = SCNSphere(radius: radius)
        sphere.segmentCount = radius > 0.4 ? 72 : 28
        sphere.materials = [material]
        let node = SCNNode(geometry: sphere)
        node.position = SCNVector3(place.0, place.1, place.2)
        node.scale = SCNVector3(scale.0, scale.1, scale.2)
        node.eulerAngles.y = turn
        return node
    }

    /// The body, turned around its axis like on a potter's wheel.
    private static func gumdrop(_ material: SCNMaterial) -> SCNGeometry {
        let rows = 64, columns = 96
        var points: [SCNVector3] = [], normals: [SCNVector3] = [], corners: [Int32] = []
        for row in 0...rows {
            let slope = (Double(row) / Double(rows) - 0.5) * .pi * 0.9999, step = 0.001
            // The normal is at right angles to the outline.
            let run = Shape.radius(at: slope + step) - Shape.radius(at: slope - step)
            let rise = Shape.height * (sin(slope + step) - sin(slope - step))
            let length = max((run * run + rise * rise).squareRoot(), 1e-9)
            for column in 0...columns {
                let turn = Double(column) / Double(columns) * 2 * .pi, r = Shape.radius(at: slope)
                points.append(SCNVector3(sin(turn) * r, Shape.height * sin(slope), cos(turn) * r))
                normals.append(SCNVector3(sin(turn) * rise / length, -run / length, cos(turn) * rise / length))
                guard row < rows, column < columns else { continue }
                let a = Int32(row * (columns + 1) + column), b = a + Int32(columns + 1)
                corners += [a, a + 1, b, a + 1, b + 1, b]
            }
        }
        let shape = SCNGeometry(sources: [SCNGeometrySource(vertices: points), SCNGeometrySource(normals: normals)],
                                elements: [SCNGeometryElement(indices: corners, primitiveType: .triangles)])
        shape.materials = [material]
        return shape
    }

    /// A curved line with tapered ends; a positive bend arches up, a negative one smiles.
    private static func arc(width: Double, bend: Double, thickness: Double, _ material: SCNMaterial) -> SCNNode {
        let path = NSBezierPath()
        let left = CGPoint(x: -width / 2, y: 0), right = CGPoint(x: width / 2, y: 0), reach = width * 0.28
        func curve(to end: CGPoint, from start: CGPoint, lift: Double) {
            let sign = end.x > start.x ? 1.0 : -1.0
            path.curve(to: end, controlPoint1: CGPoint(x: start.x + sign * reach, y: lift * 1.33), controlPoint2: CGPoint(x: end.x - sign * reach, y: lift * 1.33))
        }
        path.move(to: left)
        curve(to: right, from: left, lift: bend + thickness / 2)
        curve(to: left, from: right, lift: bend - thickness / 2)
        path.close()
        path.flatness = 0.002 // the default is meant for points, not for a head one unit wide
        let shape = SCNShape(path: path, extrusionDepth: 0.05)
        shape.materials = [material]
        return SCNNode(geometry: shape)
    }
}
