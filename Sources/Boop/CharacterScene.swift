import BoopCore
import SceneKit

/// The 3D Boop: a soft ball of fur with big teal eyes, little paws and a tuft that wobbles.
/// One unit is about the radius of its body.
@MainActor
final class CharacterScene {
    let scene = SCNScene()
    private let body = SCNNode()
    private let blob = SCNNode()
    private let face = SCNNode()
    private let tuft = SCNNode()
    private var eyes: [Eye] = []
    private var brows: [SCNNode] = []
    private var arms: [SCNNode] = []
    private var smile = SCNNode()
    private var openMouth = SCNNode()
    private(set) var puppet: Puppet!

    init(_ outfit: Outfit = Outfit()) {
        Paint.outfit = outfit
        scene.background.contents = NSColor.clear
        addLights()
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 40
        camera.position = SCNVector3(0, 1.25, 5.15) // close and a little above, so near parts look nearer
        camera.look(at: SCNVector3(0, -0.02, 0))
        camera.name = "camera"
        scene.rootNode.addChildNode(camera)
        scene.rootNode.addChildNode(body)
        build()
        puppet = makePuppet()
        puppet.settle()
    }

    var camera: SCNNode? { scene.rootNode.childNode(withName: "camera", recursively: false) }

    // MARK: Building

    /// The body is a ball, a little wider at the bottom.
    private enum Shape {
        static let height = 1.0

        static func radius(at slope: Double) -> Double { pow(max(cos(slope), 0), 0.94) * (1.12 - 0.05 * sin(slope)) }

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

    private struct Eye {
        static let radius = 0.34
        static let place = (turn: 0.45, y: 0.12)

        let look = SCNNode(), lid = SCNNode(), sparkle = SCNNode(), happy: SCNNode, sleepy: SCNNode

        static func center(_ side: Double) -> SCNVector3 { Shape.point(turn: side * place.turn, y: place.y, out: -0.2) }
    }

    /// The colors, painted for pink fur and turned to the fur Boop wears.
    @MainActor private enum Paint {
        static var outfit = Outfit()
        private static func color(_ red: Double, _ green: Double, _ blue: Double) -> NSColor {
            let tone = outfit.tone(SIMD3(red, green, blue))
            return NSColor(srgbRed: tone.x, green: tone.y, blue: tone.z, alpha: 1)
        }
        static var skin: NSColor { color(0.97, 0.68, 0.77) }
        /// Pads and cheeks stay pink under every coat.
        static let pale = NSColor(srgbRed: 0.98, green: 0.62, blue: 0.68, alpha: 1)
        static var lid: NSColor { color(0.97, 0.68, 0.75) }
        static let ink = NSColor(srgbRed: 0.33, green: 0.12, blue: 0.19, alpha: 1)
        // Fur, as red, green and blue.
        static var pink: SIMD3<Double> { outfit.tone(SIMD3(1, 0.76, 0.83)) }
        static var mauve: SIMD3<Double> { outfit.tone(SIMD3(0.95, 0.7, 0.86)) }
        static let blush = SIMD3(1, 0.5, 0.57)
        static var iris: SIMD3<Double> { SIMD3(outfit.eyes.red, outfit.eyes.green, outfit.eyes.blue) }
        static var extra: NSColor { NSColor(srgbRed: outfit.extraColor.red, green: outfit.extraColor.green, blue: outfit.extraColor.blue, alpha: 1) }
        static var brow: SIMD3<Double> { outfit.tone(SIMD3(0.8, 0.42, 0.53)) }
    }

    private func build() {
        body.eulerAngles.y = -0.27
        body.addChildNode(blob)
        // The blob squashes toward its feet, not its middle.
        blob.pivot = SCNMatrix4MakeTranslation(0, -Shape.height, 0)
        blob.position.y = -Shape.height
        blob.addChildNode(SCNNode(geometry: Self.ballOfFur(Self.matte(Paint.skin, roughness: 0.9))))
        let (pink, mauve, blush) = (Paint.pink, Paint.mauve, Paint.blush)
        blob.addChildNode(Self.fur(26_000, length: 0.2) { up, turn in
            let slope = asin(up), place = Shape.point(turn: turn, y: Shape.height * up)
            let (x, y, z) = (Double(place.x), Double(place.y), Double(place.z))
            func distance(to other: SCNVector3) -> Double {
                (pow(x - Double(other.x), 2) + pow(y - Double(other.y), 2) + pow(z - Double(other.z), 2)).squareRoot()
            }
            let toEye = min(distance(to: Eye.center(-1)), distance(to: Eye.center(1))) - Eye.radius
            let toMouth = distance(to: Shape.point(turn: 0, y: -0.1))
            // None in the eyes, and short around them and the mouth.
            guard toEye > 0.03 else { return nil }
            let share = z < 0 ? 1 : min(0.3 + toEye * 2.2, max(0.22, (toMouth - 0.12) * 1.8), 1)
            let normal = Shape.normal(turn: turn, slope: slope)
            // Combed away from the nose, and down a little by its own weight.
            let flow = SIMD3(x, y + 0.05, z - 1.1), size = max((flow * flow).sum().squareRoot(), 0.01)
            let comb = flow / size * 0.75 + SIMD3(0, -0.22, 0)
            let toCheek = min(distance(to: Shape.point(turn: -0.78, y: -0.2)), distance(to: Shape.point(turn: 0.78, y: -0.2)))
            let warmth = 0.85 * exp(-pow(toCheek / 0.2, 2)), low = min(max(0.35 - y * 0.6, 0), 1)
            let color = pink + (mauve - pink) * low
            // Locks of hair that lean the same way, instead of every hair for itself.
            let lock = SIMD3(sin(x * 7 + sin(y * 9) * 1.4), sin(y * 8 + sin(z * 7) * 1.4) * 0.6, sin(z * 7 + sin(x * 9) * 1.4)) * 0.22
            // Cheeks puff out on both sides of the mouth, and the fur below lies in their shadow.
            let front = max(0, z), cheeks = front * exp(-pow((y + 0.2) / 0.2, 2)) * min(1, abs(x) / 0.34) * min(1, toEye * 4)
            let puffed = SCNVector3(x + Double(normal.x) * 0.2 * cheeks, y + Double(normal.y) * 0.2 * cheeks, z + Double(normal.z) * 0.2 * cheeks)
            let chin = 0.14 * min(front * 1.3, 1) * exp(-pow((y + 0.56) / 0.17, 2))
            let socket = 0.12 * exp(-pow(toEye / 0.11, 2)), under = 0.16 * min(max((-y - 0.45) / 0.55, 0), 1)
            let light = (1 - chin) * (1 - socket) * (1 - under) * (1 + 0.03 * sin(x * 13 + y * 5) * sin(y * 11 + z * 8))
            return Hair(place: puffed, normal: normal, share: share, comb: comb + lock * min(share * 1.6, 1),
                        color: (color + (blush - color) * warmth) * light)
        })
        blob.addChildNode(face)
        buildFace()
        buildTuft()
        for side in [-1.0, 1.0] { buildLimbs(side) }
        for side in [-1.0, 1.0] { buildEar(side) }
        buildExtra()
    }

    private func buildFace() {
        let ink = Self.matte(Paint.ink, roughness: 0.95)
        for side in [-1.0, 1.0] {
            let r = Eye.radius, socket = SCNNode()
            socket.position = Eye.center(side)
            socket.eulerAngles = SCNVector3(-0.06, side * 0.16, 0)
            let white = Self.matte(NSColor(srgbRed: 0.97, green: 0.96, blue: 0.95, alpha: 1), roughness: 0.12)
            socket.addChildNode(Self.ball(r * 0.995, white, at: (0, 0, 0)))
            // Darker toward the rim and below the lid, as in a real socket.
            socket.addChildNode(Self.cap(r, angle: 1.45) { ring, turn in
                let rim = pow(ring, 3) * 0.2, shade = max(0, sin(turn)) * ring * 0.2
                return SIMD3(1, 0.97, 0.96) * (1 - min(rim + shade, 0.75))
            })

            let arcs = [true, false].map { isHappy -> SCNNode in
                // Follows the round lid, so it fits from every side.
                let arc = Self.line(0.03, ink) { t in
                    let up = (isHappy ? 1 : -1) * (0.38 * (1 - t * t) - 0.24), aside = 0.72 * t, out = r * 1.05 + 0.035
                    return SCNVector3(out * sin(aside) * cos(up), out * sin(up), out * cos(aside) * cos(up))
                }
                socket.addChildNode(arc)
                return arc
            }
            let eye = Eye(happy: arcs[0], sleepy: arcs[1])
            // Dark at the rim, bright below, where the light falls through.
            let iris = Paint.iris
            eye.look.addChildNode(Self.cap(r * 1.004, angle: 0.98) { ring, turn in
                let glow = max(0, -sin(turn)) * 0.5 + 0.35, fibers = 0.1 * sin(turn * 41) * sin(turn * 17)
                let shade = ring > 0.9 ? 0.25 : min(glow + fibers + 0.25 * ring, 1)
                return iris * shade
            })
            eye.look.addChildNode(Self.cap(r * 1.012, angle: 0.64) { _, _ in SIMD3(repeating: 0.012) })
            socket.addChildNode(eye.look)
            for (turn, up, size) in [(-0.28, 0.36, 0.09), (0.32, -0.34, 0.045), (0.36, 0.3, 0.026)] {
                let glint = SCNNode()
                glint.eulerAngles = SCNVector3(-up, turn, 0)
                glint.addChildNode(Self.ball(size, Self.glow, at: (0, 0, r * 1.012), scale: (1, 1.15, 0.2)))
                eye.sparkle.addChildNode(glint)
            }
            socket.addChildNode(eye.sparkle)

            let skin = Self.matte(Paint.lid, roughness: 0.55)
            eye.lid.addChildNode(Self.cap(r * 1.05, angle: .pi / 2, skin))
            // Furry like the rest, so that a shut eye melts into the face.
            eye.lid.addChildNode(Self.fur(5_000, length: 0.06) { up, turn in
                let across = (1 - up * up).squareRoot(), out = SCNVector3(sin(turn) * across, up, cos(turn) * across)
                guard out.z > 0.02 else { return nil }
                let place = SCNVector3(out.x * CGFloat(r * 1.05), out.y * CGFloat(r * 1.05), out.z * CGFloat(r * 1.05))
                return Hair(place: place, normal: out, share: 1, comb: SIMD3(0, -0.5, 0), color: Paint.pink)
            })
            socket.addChildNode(eye.lid)
            let below = Self.cap(r * 1.05, angle: .pi / 2, skin)
            below.eulerAngles.x = 2.62
            socket.addChildNode(below)
            face.addChildNode(socket)
            eyes.append(eye)

            let brow = SCNNode()
            brow.position = Shape.point(turn: side * 0.42, y: 0.62, out: 0.13)
            brow.eulerAngles = SCNVector3(-0.5, side * 0.42, -side * 0.2)
            brow.addChildNode(Self.furBall(500, radius: 0.085, stretch: SIMD3(1.1, 0.42, 0.42), length: 0.04, color: Paint.brow))
            face.addChildNode(brow)
            brows.append(brow)
        }
        let nose = Self.matte(NSColor(srgbRed: 0.88, green: 0.36, blue: 0.47, alpha: 1), roughness: 0.25)
        face.addChildNode(Self.ball(0.07, nose, at: (0, -0.03, 1.2), scale: (1.15, 0.8, 0.8)))
        smile = Self.line(0.022, ink) { t in SCNVector3(0.13 * t, -0.075 * (1 - t * t), -0.02 * t * t) }
        smile.position = SCNVector3(0, -0.14, 1.21)
        openMouth = Self.ball(0.1, Self.matte(Paint.ink, roughness: 0.4), at: (0, -0.2, 1.17))
        face.addChildNode(smile)
        face.addChildNode(openMouth)
    }

    /// Longer hairs on top, which swing after every move.
    private func buildTuft() {
        tuft.position = SCNVector3(0, Shape.height - 0.06, 0.05)
        tuft.addChildNode(Self.fur(420, length: 0.34) { up, turn in
            guard up > 0 else { return nil }
            let across = (1 - up * up).squareRoot(), normal = SCNVector3(sin(turn) * across, up, cos(turn) * across)
            return Hair(place: SCNVector3(normal.x * 0.16, normal.y * 0.05, normal.z * 0.16), normal: normal, share: 0.55 + 0.25 * up,
                        comb: SIMD3(0.15, 0.3, 0.1), color: Paint.pink)
        })
        blob.addChildNode(tuft)
    }

    /// A round paw held in front, and a foot with a pale sole and toes.
    private func buildLimbs(_ side: Double) {
        let pale = Self.matte(Paint.pale, roughness: 0.6), pad = pale
        let arm = SCNNode()
        arm.position = SCNVector3(side * 0.62, -0.42, 0.8)
        let paw = Self.furBall(1_400, radius: 0.17, stretch: SIMD3(0.95, 1.15, 1), length: 0.075, color: Paint.pink)
        paw.position = SCNVector3(-side * 0.1, -0.08, 0.3)
        paw.eulerAngles.z = -side * 0.5
        arm.addChildNode(paw)
        body.addChildNode(arm)
        arms.append(arm)

        let foot = SCNNode()
        foot.position = SCNVector3(side * 0.42, -0.93, 0.86)
        foot.eulerAngles = SCNVector3(-0.3, side * 0.3, -side * 0.15)
        foot.addChildNode(Self.furBall(2_000, radius: 0.24, stretch: SIMD3(0.95, 0.95, 0.75), length: 0.075, color: Paint.pink))
        foot.addChildNode(Self.ball(0.1, pale, at: (0, -0.05, 0.2), scale: (1.1, 0.9, 0.4)))
        for x in [-0.1, 0.0, 0.1] { foot.addChildNode(Self.ball(0.036, pad, at: (x, 0.1 - abs(x) * 0.35, 0.215), scale: (1, 1, 0.5))) }
        body.addChildNode(foot)
    }

    private func buildEar(_ side: Double) {
        let ear = SCNNode(), inside = Self.matte(Paint.pale, roughness: 0.7)
        switch Paint.outfit.ears {
        case .none: return
        case .bear:
            ear.position = SCNVector3(side * 0.8, 1.0, 0)
            ear.eulerAngles = SCNVector3(-0.1, side * 0.2, -side * 0.5)
            ear.addChildNode(Self.furBall(1_800, radius: 0.29, stretch: SIMD3(1, 1, 0.6), length: 0.08, color: Paint.pink))
            ear.addChildNode(Self.ball(0.19, inside, at: (0, 0.03, 0.16), scale: (1, 1, 0.5)))
        case .cat:
            ear.position = SCNVector3(side * 0.68, 0.82, 0.08)
            ear.eulerAngles = SCNVector3(-0.05, side * 0.25, -side * 0.42)
            ear.addChildNode(Self.furCone(2_600, radius: 0.32, height: 0.68, length: 0.08, color: Paint.pink))
            let lining = SCNNode(geometry: SCNCone(topRadius: 0.01, bottomRadius: 0.19, height: 0.46))
            lining.geometry?.materials = [inside]
            lining.position = SCNVector3(0, 0.29, 0.17)
            lining.scale = SCNVector3(1, 1, 0.55)
            lining.eulerAngles.x = -0.18
            ear.addChildNode(lining)
        case .bunny:
            ear.position = SCNVector3(side * 0.34, 1.2, -0.02)
            ear.eulerAngles = SCNVector3(-0.08, side * 0.15, -side * 0.2)
            ear.addChildNode(Self.furBall(2_400, radius: 0.16, stretch: SIMD3(1, 2.7, 0.65), length: 0.07, color: Paint.pink))
            ear.addChildNode(Self.ball(0.11, inside, at: (0, 0.04, 0.125), scale: (0.85, 3, 0.45)))
        }
        blob.addChildNode(ear)
    }

    /// Something to wear.
    private func buildExtra() {
        let cloth = Self.matte(Paint.extra, roughness: 0.5), item = SCNNode()
        func add(_ geometry: SCNGeometry, _ material: SCNMaterial, at place: SCNVector3, turn: SCNVector3 = SCNVector3(0, 0, 0)) {
            geometry.materials = [material]
            let node = SCNNode(geometry: geometry)
            node.position = place
            node.eulerAngles = turn
            item.addChildNode(node)
        }
        switch Paint.outfit.extra {
        case .none: return
        case .bow:
            for side in [-1.0, 1.0] {
                let loop = SCNCone(topRadius: 0.05, bottomRadius: 0.19, height: 0.32)
                loop.radialSegmentCount = 40
                add(loop, cloth, at: SCNVector3(side * 0.17, 0, 0), turn: SCNVector3(0, 0, side * .pi / 2))
                item.childNodes.last?.scale = SCNVector3(1, 1, 0.6)
                item.addChildNode(Self.ball(0.19, cloth, at: (side * 0.33, 0, 0), scale: (0.3, 1, 0.6)))
            }
            item.addChildNode(Self.ball(0.085, cloth, at: (0, 0, 0.03), scale: (1, 1.15, 1)))
            item.position = SCNVector3(0.5, 1.04, 0.52)
            item.eulerAngles = SCNVector3(-0.35, 0.35, -0.42)
        case .partyHat:
            tuft.isHidden = true
            let cone = SCNCone(topRadius: 0.015, bottomRadius: 0.32, height: 0.62)
            cone.radialSegmentCount = 60
            add(cone, cloth, at: SCNVector3(0, 0.31, 0))
            for (up, turn) in [(0.12, 0.5), (0.14, -0.75), (0.28, -0.1), (0.32, 0.95), (0.42, 0.35)] {
                let across = 0.32 * (1 - up / 0.62) + 0.004
                item.addChildNode(Self.ball(0.038, Self.matte(.white), at: (sin(turn) * across, up, cos(turn) * across)))
            }
            item.addChildNode(Self.furBall(500, radius: 0.075, stretch: SIMD3(1, 1, 1), length: 0.05, color: SIMD3(1, 0.97, 0.94)))
            item.childNodes.last?.position.y = 0.63
            item.position = SCNVector3(-0.1, 1.06, 0.1)
            item.scale = SCNVector3(1.15, 0.86, 1.15)
            item.eulerAngles = SCNVector3(0.06, 0, 0.12)
        case .crown:
            tuft.isHidden = true
            let metal = Self.matte(Paint.extra, roughness: 0.28), ring = SCNTube(innerRadius: 0.35, outerRadius: 0.39, height: 0.17)
            metal.metalness.contents = 0.35
            ring.radialSegmentCount = 72
            add(ring, metal, at: SCNVector3(0, 0.08, 0))
            for point in 0..<8 {
                let turn = Double(point) / 8 * 2 * .pi, x = sin(turn) * 0.37, z = cos(turn) * 0.37
                let spike = SCNCone(topRadius: 0.012, bottomRadius: 0.115, height: 0.2)
                add(spike, metal, at: SCNVector3(x, 0.25, z), turn: SCNVector3(0, turn, 0))
                item.childNodes.last?.scale = SCNVector3(1, 1, 0.22)
                item.addChildNode(Self.ball(0.036, metal, at: (x, 0.37, z)))
            }
            item.position = SCNVector3(0, 1.12, 0.1)
            item.eulerAngles.x = 0.12
            item.scale = SCNVector3(1.2, 1.15, 1.2)
        case .glasses:
            for side in [-1.0, 1.0] {
                let frame = SCNTorus(ringRadius: 0.36, pipeRadius: 0.03)
                frame.ringSegmentCount = 72
                let center = Eye.center(side)
                add(frame, cloth, at: SCNVector3(center.x * 1.04, center.y + 0.06, center.z + 0.33), turn: SCNVector3(.pi / 2 - 0.06, side * 0.16, 0))
            }
            let z = Double(Eye.center(1).z) + 0.37
            item.addChildNode(Self.line(0.03, cloth) { t in SCNVector3(0.075 * t, 0.23 + 0.02 * (1 - t * t), z) })
            // Turns with the face, so it stays on the eyes.
            face.addChildNode(item)
            return
        case .flower:
            for petal in 0..<6 {
                let turn = Double(petal) / 6 * 2 * .pi
                item.addChildNode(Self.ball(0.14, cloth, at: (sin(turn) * 0.17, cos(turn) * 0.17, 0), scale: (1, 1, 0.45)))
            }
            item.addChildNode(Self.ball(0.11, Self.matte(NSColor(srgbRed: 1, green: 0.8, blue: 0.25, alpha: 1)), at: (0, 0, 0.05), scale: (1, 1, 0.6)))
            item.position = SCNVector3(0.52, 1.0, 0.56)
            item.eulerAngles = SCNVector3(-0.45, 0.4, 0)
        case .beanie:
            tuft.isHidden = true
            let light = Self.matte(Paint.extra.blended(withFraction: 0.35, of: .white) ?? Paint.extra, roughness: 0.8)
            item.addChildNode(Self.ball(0.76, Self.matte(Paint.extra, roughness: 0.9), at: (0, 0, 0), scale: (1, 0.74, 1)))
            // Ribs all around the cuff.
            for rib in 0..<44 {
                let turn = Double(rib) / 44 * 2 * .pi
                item.addChildNode(Self.ball(0.075, light, at: (sin(turn) * 0.78, 0.02, cos(turn) * 0.78), scale: (0.85, 1.7, 0.85), turn: turn))
            }
            item.addChildNode(Self.furBall(900, radius: 0.13, stretch: SIMD3(1, 1, 1), length: 0.08, color: SIMD3(1, 0.97, 0.94)))
            item.childNodes.last?.position.y = 0.64
            item.position = SCNVector3(0, 0.86, 0)
            item.eulerAngles.x = -0.1
        case .halo:
            let ring = SCNTorus(ringRadius: 0.5, pipeRadius: 0.055), light = Self.matte(Paint.extra, roughness: 0.3)
            ring.ringSegmentCount = 80
            light.emission.contents = Paint.extra
            light.emission.intensity = 0.55
            add(ring, light, at: SCNVector3(0, 0, 0))
            item.position = SCNVector3(0, 1.52, 0)
            item.eulerAngles = SCNVector3(0.16, 0, -0.1)
        case .bowTie:
            for side in [-1.0, 1.0] {
                let loop = SCNCone(topRadius: 0.05, bottomRadius: 0.2, height: 0.3)
                loop.radialSegmentCount = 40
                add(loop, cloth, at: SCNVector3(side * 0.16, 0, 0), turn: SCNVector3(0, 0, side * .pi / 2))
                item.childNodes.last?.scale = SCNVector3(1, 1, 0.55)
                item.addChildNode(Self.ball(0.2, cloth, at: (side * 0.31, 0, 0), scale: (0.26, 1, 0.55)))
            }
            item.addChildNode(Self.ball(0.08, cloth, at: (0, 0, 0.04), scale: (1, 1.1, 1)))
            item.position = Shape.point(turn: 0, y: -0.47, out: 0.24)
            item.eulerAngles.x = 0.22
        case .wizardHat:
            tuft.isHidden = true
            let brim = SCNCylinder(radius: 0.66, height: 0.05), cone = SCNCone(topRadius: 0.02, bottomRadius: 0.42, height: 0.62)
            brim.radialSegmentCount = 72
            cone.radialSegmentCount = 72
            add(brim, cloth, at: SCNVector3(0, 0, 0))
            add(cone, cloth, at: SCNVector3(0, 0.31, 0))
            let gold = Self.matte(NSColor(srgbRed: 1, green: 0.82, blue: 0.3, alpha: 1), roughness: 0.35)
            let band = SCNTube(innerRadius: 0.38, outerRadius: 0.415, height: 0.09)
            band.radialSegmentCount = 72
            add(band, gold, at: SCNVector3(0, 0.07, 0))
            for (up, turn) in [(0.2, -0.35), (0.22, 0.6), (0.34, 0.1), (0.4, -0.8), (0.47, 0.4)] {
                let across = 0.42 * (1 - up / 0.64) + 0.006
                item.addChildNode(Self.star(0.062, gold, at: SCNVector3(sin(turn) * across, up, cos(turn) * across), turn: turn))
            }
            item.position = SCNVector3(-0.04, 1.12, 0.12)
            item.eulerAngles = SCNVector3(0.12, 0, 0.1)
        case .topHat:
            tuft.isHidden = true
            let brim = SCNCylinder(radius: 0.6, height: 0.05), crown = SCNCylinder(radius: 0.4, height: 0.48), band = SCNTube(innerRadius: 0.39, outerRadius: 0.412, height: 0.12)
            for round in [brim, crown] { round.radialSegmentCount = 72 }
            band.radialSegmentCount = 72
            add(brim, cloth, at: SCNVector3(0, 0, 0))
            add(crown, cloth, at: SCNVector3(0, 0.25, 0))
            add(band, Self.matte(NSColor(srgbRed: 0.86, green: 0.2, blue: 0.3, alpha: 1), roughness: 0.5), at: SCNVector3(0, 0.09, 0))
            item.position = SCNVector3(0.06, 1.14, 0.12)
            item.eulerAngles = SCNVector3(0.12, 0, -0.12)
        case .headphones:
            item.addChildNode(Self.line(0.06, cloth, beads: 160) { t in SCNVector3(1.36 * sin(t * 1.5), 1.32 * cos(t * 1.5), 0) })
            for side in [-1.0, 1.0] {
                item.addChildNode(Self.ball(0.4, cloth, at: (side * 1.38, 0.08, 0.05), scale: (0.4, 1, 1)))
                item.addChildNode(Self.ball(0.38, Self.matte(NSColor(white: 0.16, alpha: 1), roughness: 0.8), at: (side * 1.27, 0.08, 0.05), scale: (0.4, 1, 1)))
            }
        }
        blob.addChildNode(item)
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
                node.light?.shadowRadius = 7
                node.light?.shadowSampleCount = 16
                node.light?.shadowBias = 6
                node.light?.shadowMapSize = CGSize(width: 1024, height: 1024)
                node.light?.shadowColor = NSColor(srgbRed: 0.45, green: 0.1, blue: 0.3, alpha: 0.4)
                node.light?.orthographicScale = 4
            }
            scene.rootNode.addChildNode(node)
        }
        light(.directional, 900, NSColor(red: 1, green: 0.95, blue: 0.88, alpha: 1), from: SCNVector3(-5, 6, 4.5))
        light(.directional, 650, NSColor(red: 0.72, green: 0.8, blue: 1, alpha: 1), from: SCNVector3(5, 3, -4)) // an edge of light behind
        light(.directional, 230, NSColor(red: 1, green: 0.88, blue: 0.92, alpha: 1), from: SCNVector3(5, 0, 5))
        // A room to reflect: bright above, dark below, with a window. It lights the top more than the belly.
        scene.lightingEnvironment.contents = NSImage(size: NSSize(width: 256, height: 128), flipped: false) { frame in
            NSGradient(colorsAndLocations: (NSColor(srgbRed: 0.5, green: 0.32, blue: 0.42, alpha: 1), 0), (NSColor(srgbRed: 0.68, green: 0.6, blue: 0.66, alpha: 1), 0.5),
                       (NSColor(srgbRed: 0.95, green: 0.93, blue: 0.98, alpha: 1), 1))?.draw(in: frame, angle: 90)
            NSColor.white.setFill()
            NSBezierPath(roundedRect: NSRect(x: 40, y: 78, width: 34, height: 30), xRadius: 4, yRadius: 4).fill()
            return true
        }
        scene.lightingEnvironment.intensity = 1.0
        // The ground is only there for the shadow under Boop.
        let shadow = SCNPlane(width: 3.4, height: 2.6), paint = SCNMaterial()
        paint.lightingModel = .constant
        paint.writesToDepthBuffer = false
        paint.diffuse.contents = NSImage(size: NSSize(width: 128, height: 128), flipped: false) { frame in
            NSGradient(colorsAndLocations: (NSColor(white: 0, alpha: 0.5), 0), (NSColor(white: 0, alpha: 0.2), 0.32), (NSColor(white: 0, alpha: 0.05), 0.55), (NSColor(white: 0, alpha: 0), 0.7))?.draw(in: NSBezierPath(ovalIn: frame), relativeCenterPosition: .zero)
            return true
        }
        shadow.materials = [paint]
        let ground = SCNNode(geometry: shadow)
        ground.position = SCNVector3(0, -1.12, 0.25)
        ground.eulerAngles.x = -CGFloat.pi / 2
        ground.castsShadow = false
        ground.renderingOrder = -1
        scene.rootNode.addChildNode(ground)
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
    func show(openness: Double) { puppet.settle(openness: openness) }
    #endif

    private func makePuppet() -> Puppet {
        Puppet { [body, blob, face, tuft, eyes, brows, arms, smile, openMouth] motion in
            // Shut eyes are lids with a line on them, and the line tells happy from asleep.
            let isOpen = motion.eyes == .open
            for eye in eyes {
                eye.lid.eulerAngles.x = CGFloat(-0.35 - (isOpen ? 2.2 * motion.openness : 0))
                eye.sparkle.isHidden = !isOpen
                eye.sparkle.opacity = CGFloat(min(max((motion.openness - 0.5) / 0.4, 0), 1))
                eye.look.eulerAngles = SCNVector3(-0.08 - 0.22 * motion.gazeY.value, 0.12 + 0.26 * motion.gazeX.value, 0)
                for (line, kind) in [(eye.happy, CharacterMotion.Eyes.happy), (eye.sleepy, .sleepy)] {
                    line.isHidden = motion.eyes != kind
                    line.scale = SCNVector3(1, max(motion.openness, 0.03), 1)
                }
            }
            let sadness = max(0, -motion.smileHeight.value), joy = motion.eyes == .happy ? motion.openness : 0
            for (index, brow) in brows.enumerated() {
                brow.position.y = CGFloat(0.62 + 0.06 * joy - 0.05 * sadness + 0.03 * motion.gazeY.value)
                brow.eulerAngles.z = CGFloat((index == 0 ? 1 : -1) * (0.2 + 0.3 * sadness))
            }
            let size = max(motion.mouthSize, 0.03), yawn = motion.yawn.value
            openMouth.isHidden = !motion.isMouthOpen
            openMouth.scale = SCNVector3((0.85 + 0.25 * yawn) * size, (1 + 0.5 * yawn) * size, 0.35)
            smile.isHidden = motion.isMouthOpen
            // Never quite flat, because that has no normals to light.
            let curve = motion.smileHeight.value * size
            smile.scale = SCNVector3(motion.smileWidth.value * size, abs(curve) < 0.02 ? 0.02 : curve, 1)
            // The body is round, so turning the face slides it over the surface.
            face.eulerAngles.y = CGFloat(motion.gazeX.value * 0.1)
            face.position.y = CGFloat(motion.gazeY.value * 0.03)
            blob.eulerAngles.z = CGFloat(motion.lean.value)
            // Keeps its volume, so it bulges as it is pressed flat.
            let wide = 1 / motion.squash.value.squareRoot()
            blob.scale = SCNVector3(wide, motion.squash.value, wide)
            tuft.eulerAngles.z = CGFloat(motion.antenna.value)
            body.scale = SCNVector3(1 - motion.swell, 1 + motion.swell, 1 - motion.swell)
            body.eulerAngles.z = CGFloat(motion.sway)
            body.position.y = CGFloat(motion.height)
            for (index, arm) in arms.enumerated() { arm.eulerAngles.x = CGFloat(-3 * motion.tap(paw: index)) }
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

        func settle(openness: Double? = nil) { change { $0.settle(openness: openness) } }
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
    private static func ballOfFur(_ material: SCNMaterial) -> SCNGeometry {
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

    private struct Hair {
        var place: SCNVector3, normal: SCNVector3
        /// How much of the full length, which way it is brushed, and its color.
        var share: Double, comb: SIMD3<Double>, color: SIMD3<Double>
    }

    private static func furBall(_ count: Int, radius: Double, stretch: SIMD3<Double>, length: Double, color: SIMD3<Double>) -> SCNNode {
        let node = ball(radius, matte(NSColor(srgbRed: color.x * 0.7, green: color.y * 0.7, blue: color.z * 0.7, alpha: 1), roughness: 0.9),
                        at: (0, 0, 0), scale: (stretch.x, stretch.y, stretch.z))
        let holder = SCNNode()
        holder.addChildNode(node)
        holder.addChildNode(fur(count, length: length) { up, turn in
            let across = (1 - up * up).squareRoot(), out = SIMD3(sin(turn) * across, up, cos(turn) * across)
            let place = out * stretch * radius, slant = out / stretch, normal = slant / (slant * slant).sum().squareRoot()
            return Hair(place: SCNVector3(place.x, place.y, place.z), normal: SCNVector3(normal.x, normal.y, normal.z), share: 1,
                        comb: SIMD3(0, 0.2, 0), color: color)
        })
        return holder
    }

    /// A pointed, furry ear, a little flat, standing on its base.
    private static func furCone(_ count: Int, radius: Double, height: Double, length: Double, color: SIMD3<Double>) -> SCNNode {
        let holder = SCNNode(), cone = SCNCone(topRadius: 0.01, bottomRadius: radius, height: height)
        cone.materials = [matte(NSColor(srgbRed: color.x * 0.7, green: color.y * 0.7, blue: color.z * 0.7, alpha: 1), roughness: 0.9)]
        let inside = SCNNode(geometry: cone)
        inside.position.y = height / 2
        holder.addChildNode(inside)
        let slant = (height * height + radius * radius).squareRoot()
        holder.addChildNode(fur(count, length: length) { up, turn in
            // Fewer toward the tip, where there is less to cover.
            let share = 1 - ((1 - up) / 2).squareRoot(), across = radius * (1 - share)
            return Hair(place: SCNVector3(sin(turn) * across, height * share, cos(turn) * across),
                        normal: SCNVector3(sin(turn) * height / slant, radius / slant, cos(turn) * height / slant), share: 1 - share * 0.4,
                        comb: SIMD3(0, 0.6, 0), color: color)
        })
        holder.scale.z = 0.55
        return holder
    }

    /// Thousands of hairs in one mesh, so they cost a single draw. Each is a flat blade that bends once.
    /// `surface` describes the hair at a height from -1 to 1 and a turn around the axis, or nil for a bare spot.
    private static func fur(_ count: Int, length: Double, on surface: (Double, Double) -> Hair?) -> SCNNode {
        var points: [SCNVector3] = [], normals: [SCNVector3] = [], shades: [Float] = [], corners: [Int32] = []
        // Always the same coat, so pictures can be compared.
        var seed: UInt64 = 7
        func random() -> Double {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(seed >> 33) / Double(1 << 31) * 2 - 1
        }
        func linear(_ value: Double) -> Float { Float(pow(min(max(value, 0), 1), 2.2)) }
        for index in 0..<count {
            // A golden spiral spreads them evenly.
            guard let hair = surface(1 - 2 * (Double(index) + 0.5) / Double(count), Double(index) * 2.399963) else { continue }
            let out = SIMD3(Double(hair.normal.x), Double(hair.normal.y), Double(hair.normal.z))
            let root = SIMD3(Double(hair.place.x), Double(hair.place.y), Double(hair.place.z))
            let isStray = random() > 0.95
            let reach = length * hair.share * (1 + 0.28 * random()) * (isStray ? 1.16 : 1), width = 0.024 + 0.005 * random() // thinner ones turn to grain at the size of the notch
            let wild = isStray ? 0.3 : 0.22
            let lean = hair.comb + SIMD3(random(), random(), random()) * wild
            // Starts straight out and gives in to the comb further along.
            let middle = root + (out + lean * 0.35) * reach * 0.5
            let tip = middle + (out * 0.62 + lean * 0.95) * reach * 0.5
            // Its flat side faces any which way.
            let spin = random() * .pi, flat = max((out.x * out.x + out.z * out.z).squareRoot(), 1e-6)
            let a = SIMD3(out.z / flat, 0, -out.x / flat), b = SIMD3(out.y * a.z - out.z * a.y, out.z * a.x - out.x * a.z, out.x * a.y - out.y * a.x)
            let across = (a * cos(spin) + b * sin(spin)) * width
            let first = Int32(points.count), light = 1 + 0.04 * random()
            for (place, shade) in [(root - across, 0.84), (root + across, 0.84), (middle - across * 0.8, 0.95), (middle + across * 0.8, 0.95), (tip, 1.02)] {
                points.append(SCNVector3(place.x, place.y, place.z))
                let color = hair.color * shade * light
                shades += [linear(color.x), linear(color.y), linear(color.z)]
            }
            // Lit like the skin below, which is what makes it look soft and not like spikes.
            // Toward the tip its own direction counts too, which brings out the locks.
            let end = out + lean * 0.35, size = max((end * end).sum().squareRoot(), 0.01)
            normals += Array(repeating: hair.normal, count: 4) + [SCNVector3(end.x / size, end.y / size, end.z / size)]
            // Both sides are drawn as fronts. A back side would be lit from behind, and speckle the coat with dark.
            for (a, b, c) in [(0, 1, 2), (1, 3, 2), (2, 3, 4)] as [(Int32, Int32, Int32)] {
                corners += [first + a, first + b, first + c, first + a, first + c, first + b]
            }
        }
        let coat = SCNGeometry(sources: [SCNGeometrySource(vertices: points), SCNGeometrySource(normals: normals), colors(shades)],
                               elements: [SCNGeometryElement(indices: corners, primitiveType: .triangles)])
        let material = matte(.white, roughness: 0.85)
        coat.materials = [material]
        let node = SCNNode(geometry: coat)
        node.castsShadow = false
        return node
    }

    private static func colors(_ shades: [Float]) -> SCNGeometrySource {
        SCNGeometrySource(data: shades.withUnsafeBufferPointer { Data(buffer: $0) }, semantic: .color, vectorCount: shades.count / 3,
                          usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
    }

    /// Part of a ball's skin around its front. Painted by `color`, from the middle at 0 to the rim at 1, or made of one material.
    private static func cap(_ radius: Double, angle: Double, _ material: SCNMaterial? = nil,
                            color: (Double, Double) -> SIMD3<Double> = { _, _ in SIMD3(repeating: 1) }) -> SCNNode {
        let rings = 14, columns = 72
        var points: [SCNVector3] = [], normals: [SCNVector3] = [], shades: [Float] = [], corners: [Int32] = []
        for ring in 0...rings {
            let share = Double(ring) / Double(rings), open = share * angle
            for column in 0...columns {
                let turn = Double(column) / Double(columns) * 2 * .pi
                let out = SCNVector3(cos(turn) * sin(open), sin(turn) * sin(open), cos(open))
                points.append(SCNVector3(out.x * CGFloat(radius), out.y * CGFloat(radius), out.z * CGFloat(radius)))
                normals.append(out)
                let shade = color(share, turn)
                shades += [shade.x, shade.y, shade.z].map { Float(pow(max($0, 0), 2.2)) }
                guard ring < rings, column < columns else { continue }
                let a = Int32(ring * (columns + 1) + column), b = a + Int32(columns + 1)
                corners += [a, b, a + 1, a + 1, b, b + 1]
            }
        }
        let shape = SCNGeometry(sources: [SCNGeometrySource(vertices: points), SCNGeometrySource(normals: normals), colors(shades)],
                                elements: [SCNGeometryElement(indices: corners, primitiveType: .triangles)])
        let skin = material ?? matte(.white, roughness: 0.15)
        skin.isDoubleSided = true
        shape.materials = [skin]
        return SCNNode(geometry: shape)
    }

    /// A small star that lies flat against something round.
    private static func star(_ size: Double, _ material: SCNMaterial, at place: SCNVector3, turn: Double) -> SCNNode {
        let path = NSBezierPath()
        for corner in 0..<10 {
            let angle = Double(corner) / 10 * 2 * .pi, reach = corner % 2 == 0 ? 10.0 : 4.6 // drawn large, because small curves lose their shape
            let point = NSPoint(x: sin(angle) * reach, y: cos(angle) * reach)
            if corner == 0 { path.move(to: point) } else { path.line(to: point) }
        }
        path.close()
        let shape = SCNShape(path: path, extrusionDepth: 2)
        shape.materials = [material]
        let node = SCNNode(geometry: shape)
        node.scale = SCNVector3(size / 10, size / 10, size / 10)
        node.position = place
        node.eulerAngles = SCNVector3(-0.45, turn, 0)
        return node
    }

    /// A drawn line with tapered ends, through the places for -1 to 1.
    private static func line(_ thickness: Double, _ material: SCNMaterial, beads count: Int = 40, through place: (Double) -> SCNVector3) -> SCNNode {
        let beads = SCNNode()
        for bead in 0...count {
            let t = Double(bead) / Double(count) * 2 - 1, at = place(t)
            let sphere = SCNSphere(radius: thickness * (0.35 + 0.65 * (1 - pow(t, 4))))
            sphere.segmentCount = 12
            sphere.materials = [material]
            let node = SCNNode(geometry: sphere)
            node.position = at
            beads.addChildNode(node)
        }
        return beads.flattenedClone()
    }
}
