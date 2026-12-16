import SwiftUI

struct StartRow: View {
  let icon: String
  let title: String
  let detail: String
  let color: Color

  var body: some View {
    HStack(spacing: 13) {
      Image(systemName: icon).font(.title2).foregroundStyle(color)
        .frame(width: 42, height: 42).background(color.opacity(0.14), in: Circle())
      VStack(alignment: .leading, spacing: 4) {
        Text(title).font(.headline)
        Text(detail).font(.callout).foregroundStyle(AppColors.muted)
      }
      Spacer(minLength: 0)
      Image(systemName: "chevron.right").foregroundStyle(AppColors.muted).font(.caption.bold())
    }.padding(.vertical, 5).contentShape(Rectangle())
  }
}
