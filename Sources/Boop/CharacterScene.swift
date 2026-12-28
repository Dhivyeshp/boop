import BoopCore
import SceneKit

/// The 3D Boop: a fluffy cream gumdrop with an antenna and a laptop.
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
    private(set) var puppet: Puppet!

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
        puppet = makePuppet()
        puppet.settle()
    }

    var camera: SCNNode? { scene.rootNode.childNode(withName: "camera", recursively: false) }

    // MARK: Building

    /// The body is a gumdrop: round, and a little wider at the bottom.
    private enum Shape {
        static let height = 1.08

        static func radius(at slope: Double) -> Double { pow(max(cos(slope), 0), 0.84) * (1.1 - 0.1 * sin(slope)) }

        /// A place on the surface: `turn` to the side, `y` up from the middle.
        static func point(turn: Double, y: Double, out: Double = 0) -> SCNVector3 {
            let r = radius(at: asin(y / height)) + out
            return SCNVector3(sin(turn) * r, y, cos(turn) * r)
        }

        /// Straight away from the surface: at right angles to the outline.
        static func normal(turn: Double, slope: Double) -> SCNVector3 {
            let step = 0.001
            let run = radius(at: slope + step) - radius(at: slope - step), rise = height * (sin(slope + step) - sin(slope - step))
            let length = max((run * run + rise * rise).squareRoot(), 1e-9)
            return SCNVector3(sin(turn) * rise / length, -run / length, cos(turn) * rise / length)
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
        blob.addChildNode(Self.fur(12_000, length: 0.12) { up, turn in
            let slope = asin(up), y = Shape.height * up
            let side = abs(atan2(sin(turn), cos(turn)))
            // Short around the face, so that it stays easy to read.
            let nearFace = max(0, 1 - pow(side / 1.35, 4) - pow((y - 0.22) / 0.55, 4))
            return (Shape.point(turn: turn, y: y), Shape.normal(turn: turn, slope: slope), 1 - 0.72 * min(nearFace * 1.3, 1))
        })
        blob.addChildNode(face)
        buildFace()
        buildAntenna(pearl)
        for side in [-1.0, 1.0] {
            let foot = Self.ball(0.3, pearl, at: (side * 0.52, -1.02, 0.66), scale: (1, 0.62, 1.25), turn: side * 0.3)
            foot.addChildNode(Self.furBall(1_100, radius: 0.3))
            body.addChildNode(foot)
            let arm = SCNNode()
            arm.position = SCNVector3(side * 0.9, -0.42, 0.35)
            let paw = SCNNode(geometry: SCNCapsule(capRadius: 0.17, height: 0.82))
            paw.geometry?.materials = [pearl]
            paw.position = SCNVector3(-side * 0.09, -0.14, 0.34)
            paw.eulerAngles = SCNVector3(1.95, 0, side * 0.32)
            paw.addChildNode(Self.fur(1_500, length: 0.07) { up, turn in
                // The two round ends, with the straight part between them.
                let y = up * 0.41, middle = min(max(y, -0.24), 0.24), across = max(0.17 * 0.17 - (y - middle) * (y - middle), 0).squareRoot()
                let place = SCNVector3(sin(turn) * across, y, cos(turn) * across)
                return (place, SCNVector3(place.x / 0.17, (y - middle) / 0.17, place.z / 0.17), 1)
            })
            arm.addChildNode(paw)
            body.addChildNode(arm)
            arms.append(arm)
        }
        buildLaptop()
    }

    private func buildFace() {
        let ink = Self.matte(NSColor(white: 0.035, alpha: 1), roughness: 0.12)
        let blush = Self.matte(NSColor(srgbRed: 0.93, green: 0.56, blue: 0.53, alpha: 1), roughness: 0.7)
        for side in [-1.0, 1.0] {
            let eye = SCNNode()
            eye.position = Shape.point(turn: side * 0.36, y: 0.3, out: 0.01)
            eye.eulerAngles = SCNVector3(-0.12, side * 0.36, 0)
            eye.addChildNode(Self.ball(0.155, ink, at: (0, 0, 0), scale: (1, 1.38, 0.6)))
            eye.addChildNode(Self.ball(0.05, Self.glow, at: (-0.045, 0.09, 0.074), scale: (1, 1.2, 0.5)))
            eye.addChildNode(Self.ball(0.024, Self.glow, at: (0.05, -0.075, 0.08), scale: (1, 1, 0.5)))
            face.addChildNode(eye)
            openEyes.append(eye)
            for isHappy in [true, false] {
                let arc = Self.arc(width: 0.36, bend: isHappy ? 0.2 : -0.16, thickness: 0.085, ink)
                arc.position = Shape.point(turn: side * 0.36, y: isHappy ? 0.22 : 0.3, out: 0.05)
                arc.eulerAngles = SCNVector3(-0.12, side * 0.36, 0)
                face.addChildNode(arc)
                if isHappy { happyEyes.append(arc) } else { sleepyEyes.append(arc) }
            }
            let cheek = Self.ball(0.17, blush, at: (0, 0, 0), scale: (1, 0.72, 0.16), turn: side * 0.68)
            cheek.position = Shape.point(turn: side * 0.68, y: 0.0, out: 0.018)
            face.addChildNode(cheek)
        }
        smile = Self.arc(width: 0.26, bend: -0.12, thickness: 0.06, ink)
        smile.position = Shape.point(turn: 0, y: 0.08, out: 0.05)
        openMouth = Self.ball(0.1, Self.matte(NSColor(srgbRed: 0.3, green: 0.12, blue: 0.12, alpha: 1)), at: (0, 0, 0))
        openMouth.position = Shape.point(turn: 0, y: 0.03, out: 0.03)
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
                node.light?.shadowSampleCount = 16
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

    /// Goes to a pose by itself, frame by frame, while a view is playing.
    func take(_ pose: CharacterPose) { puppet.take(pose) }

    /// Shows a pose at once.
    func show(_ pose: CharacterPose) {
        puppet.take(pose)
        puppet.settle()
    }

    #if DEBUG
    func advance(by seconds: Double) { puppet.advance(by: seconds) }
    #endif

    private func makePuppet() -> Puppet {
        Puppet { [body, blob, face, antenna, openEyes, happyEyes, sleepyEyes, arms, smile, openMouth] motion in
            for (nodes, kind) in [(openEyes, CharacterMotion.Eyes.open), (happyEyes, .happy), (sleepyEyes, .sleepy)] {
                for node in nodes {
                    node.isHidden = motion.eyes != kind
                    node.scale = SCNVector3(1, max(motion.openness, 0.03), 1)
                }
            }
            let size = max(motion.mouthSize, 0.03), yawn = motion.yawn.value
            openMouth.isHidden = !motion.isMouthOpen
            openMouth.scale = SCNVector3((0.85 + 0.25 * yawn) * size, (1 + 0.5 * yawn) * size, 0.35)
            smile.isHidden = motion.isMouthOpen
            // Never quite flat, because that has no normals to light.
            let curve = motion.smileHeight.value * size
            smile.scale = SCNVector3(motion.smileWidth.value * size, abs(curve) < 0.02 ? 0.02 : curve, 1)
            // The body is round, so turning the face slides it over the surface.
            face.eulerAngles.y = CGFloat(motion.gazeX.value * 0.3)
            face.position.y = CGFloat(motion.gazeY.value * 0.07)
            blob.eulerAngles.z = CGFloat(motion.lean.value)
            // Keeps its volume, so it bulges as it is pressed flat.
            let wide = 1 / motion.squash.value.squareRoot()
            blob.scale = SCNVector3(wide, motion.squash.value, wide)
            antenna.eulerAngles.z = CGFloat(motion.antenna.value)
            body.scale = SCNVector3(1 - motion.swell, 1 + motion.swell, 1 - motion.swell)
            body.eulerAngles.z = CGFloat(motion.sway)
            body.position.y = CGFloat(motion.height)
            for (index, arm) in arms.enumerated() { arm.eulerAngles.x = CGFloat(-motion.tap(paw: index)) }
        }
    }

    /// Asks the motion for every frame, on the thread that draws, so a busy app can't make Boop stutter.
    final class Puppet: NSObject, SCNSceneRendererDelegate {
        private var motion = CharacterMotion()
        private var last: TimeInterval?
        private let lock = NSLock()
        private var wasResting = true
        private var isRunning = false
        /// Called on the main thread when Boop starts or stops needing a fast screen.
        var onRest: ((Bool) -> Void)?
        private let draw: (CharacterMotion) -> Void

        init(draw: @escaping (CharacterMotion) -> Void) { self.draw = draw }

        #if DEBUG
        /// Frames drawn so far, for the test that counts them.
        static var frames = 0
        #endif

        func take(_ pose: CharacterPose) {
            lock.lock()
            defer { lock.unlock() }
            motion.take(pose)
            wasResting = false
        }

        /// Moving a node asks SceneKit for another frame. So it must stop too when the view does, or they keep each other awake.
        func run(_ on: Bool) {
            lock.lock()
            isRunning = on
            lock.unlock()
        }

        func settle() { change { $0.settle() } }
        func advance(by seconds: Double) { change { $0.advance(by: seconds) } }

        func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
            lock.lock()
            let isRunning = self.isRunning
            lock.unlock()
            guard isRunning else { return }
            #if DEBUG
            Self.frames += 1
            #endif
            let passed = time - (last ?? time)
            last = time
            advance(by: passed)
            lock.lock()
            let isResting = motion.isResting, changed = isResting != wasResting
            wasResting = isResting
            lock.unlock()
            if changed { DispatchQueue.main.async { [weak self] in self?.onRest?(isResting) } }
        }

        private func change(_ body: (inout CharacterMotion) -> Void) {
            lock.lock()
            body(&motion)
            let now = motion
            lock.unlock()
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            draw(now)
            SCNTransaction.commit()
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
            let slope = (Double(row) / Double(rows) - 0.5) * .pi * 0.9999
            for column in 0...columns {
                let turn = Double(column) / Double(columns) * 2 * .pi, r = Shape.radius(at: slope)
                points.append(SCNVector3(sin(turn) * r, Shape.height * sin(slope), cos(turn) * r))
                normals.append(Shape.normal(turn: turn, slope: slope))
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

    private static func furBall(_ count: Int, radius: Double) -> SCNNode {
        fur(count, length: 0.07) { up, turn in
            let across = (1 - up * up).squareRoot(), normal = SCNVector3(sin(turn) * across, up, cos(turn) * across)
            return (SCNVector3(normal.x * radius, normal.y * radius, normal.z * radius), normal, 1)
        }
    }

    /// Thousands of soft tufts in one mesh, so they cost a single draw. `surface` gives a place, the way out and
    /// how long the fur is there, for a height from -1 to 1 and a turn around the axis.
    private static func fur(_ count: Int, length: Double, on surface: (Double, Double) -> (SCNVector3, SCNVector3, Double)) -> SCNNode {
        var points: [SCNVector3] = [], normals: [SCNVector3] = [], shades: [Float] = [], corners: [Int32] = []
        // Always the same coat, so pictures can be compared.
        var seed: UInt64 = 7
        func random() -> Double {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(seed >> 33) / Double(1 << 31) * 2 - 1
        }
        for index in 0..<count {
            // A golden spiral spreads them evenly.
            let (place, out, share) = surface(1 - 2 * (Double(index) + 0.5) / Double(count), Double(index) * 2.399963)
            let reach = length * share * (1 + 0.3 * random()), width = 0.026 + 0.006 * random()
            // Combed down a little, with some strays.
            let tip = SCNVector3(Double(out.x) + 0.35 * random(), Double(out.y) - 0.45 + 0.3 * random(), Double(out.z) + 0.35 * random())
            // Two directions along the surface.
            let flat = max((Double(out.x * out.x + out.z * out.z)).squareRoot(), 1e-6)
            let a = SCNVector3(Double(out.z) / flat, 0, -Double(out.x) / flat)
            let b = SCNVector3(out.y * a.z - out.z * a.y, out.z * a.x - out.x * a.z, out.x * a.y - out.y * a.x)
            let first = Int32(points.count), light = 0.93 + 0.07 * random()
            for corner in 0..<3 {
                let angle = Double(corner) * 2 * .pi / 3, along = cos(angle) * width, across = sin(angle) * width
                points.append(SCNVector3(Double(place.x) + Double(a.x) * along + Double(b.x) * across,
                                         Double(place.y) + Double(a.y) * along + Double(b.y) * across,
                                         Double(place.z) + Double(a.z) * along + Double(b.z) * across))
                shades += [0.8, 0.77, 0.73].map { Float($0 * light) }
            }
            points.append(SCNVector3(Double(place.x) + Double(tip.x) * reach, Double(place.y) + Double(tip.y) * reach, Double(place.z) + Double(tip.z) * reach))
            shades += [1, 0.985, 0.96].map { Float($0 * light) }
            // Lit like the skin below, which is what makes it look soft and not like spikes.
            normals += Array(repeating: out, count: 4)
            corners += [first, first + 1, first + 3, first + 1, first + 2, first + 3, first + 2, first, first + 3]
        }
        let colors = SCNGeometrySource(data: shades.withUnsafeBufferPointer { Data(buffer: $0) }, semantic: .color, vectorCount: points.count,
                                       usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
        let coat = SCNGeometry(sources: [SCNGeometrySource(vertices: points), SCNGeometrySource(normals: normals), colors],
                               elements: [SCNGeometryElement(indices: corners, primitiveType: .triangles)])
        let material = matte(NSColor(srgbRed: 0.97, green: 0.94, blue: 0.9, alpha: 1), roughness: 0.95)
        material.isDoubleSided = true
        coat.materials = [material]
        let node = SCNNode(geometry: coat)
        node.castsShadow = false
        return node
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
