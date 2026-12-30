import Shared
import FactoryKit
import SwiftUI

struct PersonBiographySection: View {

    let biography: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader("Biography")
            ExpandableText(biography)
        }
    }
}

#Preview {
    PersonBiographySection(biography: "This is my bio. There are others like it, but this one is mine. Does this movie quote sound familiar?")
        .preferredColorScheme(.dark)
}
