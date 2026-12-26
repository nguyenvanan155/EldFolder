import SwiftUI

struct Panel: View {
    var style: FolderStyle
    var body: some View {
        Group {
            if style.design.glass || style.design.wallpaper != nil { GlassPanel(design:style.design) } else { switch style.backgroundStyle {
            case .solid: style.color1
            case .gradient: LinearGradient(colors:[style.color1,style.color2],startPoint:.top,endPoint:.bottom)
            case .transparent: Color.secondary.opacity(style.frostedTransparent ? 0.24 : 0.08)
            } }
        }.brightness(style.brightness).opacity(style.opacity)
    }
}

struct Composer: View {
    @State var draft: Folder
    var save: (Folder)->Void
    @Environment(\.dismiss) private var close
    @Environment(\.accessibilityReduceMotion) private var reduced
    private let hues = ["#FF413C","#FF8F21","#FFC32E","#45D849","#1255FF","#CE40FF","#111111","#F9F9FF","#FF5370"]
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    Panel(style:draft.style)
                        .frame(width:155,height:155)
                        .clipShape(RoundedRectangle(cornerRadius:34))
                        .overlay(RoundedRectangle(cornerRadius:34).stroke(.secondary.opacity(0.28)))
                        .shadow(color:draft.style.backgroundStyle == .transparent ? .clear : draft.style.color2.opacity(0.27), radius:14,y:6)
                        .frame(maxWidth:.infinity).padding(.bottom,10)
                    Text("Tên thư mục").font(.subheadline)
                    TextField("Nhập tên thư mục",text:$draft.name)
                        .padding(14).background(.quaternary,in:RoundedRectangle(cornerRadius:14))
                    Text("Màu").font(.subheadline)
                    Picker("Màu",selection:$draft.style.backgroundStyle) {
                        Text("Đơn sắc").tag(FolderBackgroundStyle.solid)
                        Text("Chuyển màu").tag(FolderBackgroundStyle.gradient)
                        Text("Trong suốt").tag(FolderBackgroundStyle.transparent)
                    }.pickerStyle(.segmented).onChange(of:draft.style.backgroundStyle) { draft.style.transparent = false; draft.style.design.glass = false; draft.style.design.wallpaper = nil
                        if draft.style.backgroundStyle == .gradient && draft.style.colorHex1 == draft.style.colorHex2 {
                            draft.style.colorHex1 = "#5BD9FF"
                        } }
                    if draft.style.backgroundStyle != .transparent {
                        palette.transition(.opacity.combined(with:.move(edge:.top)))
                        HStack {
                            Text("Độ sáng")
                            Slider(value:$draft.style.brightness,in:-0.45...0.45)
                        }.font(.subheadline).padding().background(.quaternary,in:RoundedRectangle(cornerRadius:18))
                    }
                }.padding(20)
                    .animation(reduced ? nil : .spring(duration:0.30,bounce:0.1),value:draft.style)
            }.scrollDismissesKeyboard(.interactively)
            .navigationTitle(draft.name.isEmpty ? "Thư mục mới" : "Thư mục")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button {close()} label:{Image(systemName:"xmark")} }
                ToolbarItem(placement:.confirmationAction) {
                    Button {
                        draft.name = draft.name.trimmingCharacters(in:.whitespacesAndNewlines)
                        save(draft); Haptics.tap(); close()
                    } label: { Image(systemName:"checkmark") }
                    .buttonStyle(.borderedProminent)
                    .disabled(draft.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
    private var palette: some View {
        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:5),spacing:14) {
            ForEach(hues,id:\.self) { hex in
                Button {
                    draft.style.colorHex2 = hex
                    draft.style.colorHex1 = draft.style.backgroundStyle == .solid ? hex : (hex == "#1255FF" ? "#5BD9FF" : hex)
                    if draft.style.backgroundStyle == .gradient && hex != "#1255FF" {
                        draft.style.colorHex2 = ["#FF413C":"#9F0342","#FF8F21":"#F22824","#FFC32E":"#FF7300","#45D849":"#007F76","#CE40FF":"#5341DE","#111111":"#484848","#F9F9FF":"#AFAEC1","#FF5370":"#B51578"][hex] ?? hex
                    }
                    Haptics.tap()
                } label: {
                    Circle().fill(Color(hex:hex)).frame(width:37,height:37).overlay {
                        if draft.style.colorHex1 == hex || draft.style.colorHex2 == hex {
                            Circle().stroke(Color(hex:hex),lineWidth:2).padding(-4)
                        }
                    }
                }.buttonStyle(PressTile())
            }
            ColorPicker("Màu riêng",selection:Binding(get:{draft.style.color1},set:{
                draft.style.colorHex1 = $0.hexString
            }),supportsOpacity:false).labelsHidden()
        }.padding().background(.quaternary,in:RoundedRectangle(cornerRadius:18))
    }
}
