import SwiftUI

/// Far-zoom cluster marker: a filled circle with the member count. Tapping
/// asks the screen to zoom the camera into the cluster's cell.
public struct ClusterBubble: View {
    public let cluster: ClusterLite
    public let onTap: (ClusterLite) -> Void

    public init(cluster: ClusterLite, onTap: @escaping (ClusterLite) -> Void) {
        self.cluster = cluster
        self.onTap = onTap
    }

    private var color: Color { Color(hex: cluster.colorHex) ?? .red }

    /// 32pt base, growing slightly with the count so dense cells read as dense.
    private var diameter: CGFloat {
        switch cluster.count {
        case ..<10: return 32
        case ..<100: return 38
        default: return 44
        }
    }

    public var body: some View {
        Text(cluster.count, format: .number)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(.white)
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            .frame(width: diameter, height: diameter)
            .background(color)
            .clipShape(Circle())
            .overlay { Circle().stroke(.white, lineWidth: 2) }
            .contentShape(Circle())
            .onTapGesture { onTap(cluster) }
            .accessibilityLabel("\(cluster.count) places")
    }
}
