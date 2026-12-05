import SwiftUI

/// Port of web `CATEGORY_ICON_GROUPS` + Lucide→SF Symbol map for the category picker.
enum CategoryIcons {
    struct Group: Identifiable {
        let id: String
        let icons: [String]
        var title: String {
            switch id {
            case "financial": return Copy.zh ? "財務" : "Financial"
            case "ecommerce": return Copy.zh ? "購物" : "Shopping"
            case "food": return Copy.zh ? "飲食" : "Food"
            case "house": return Copy.zh ? "家居" : "Home"
            case "animal": return Copy.zh ? "動物" : "Animals"
            case "baby": return Copy.zh ? "嬰兒" : "Baby"
            case "holiday": return Copy.zh ? "假期" : "Holiday"
            case "health": return Copy.zh ? "健康" : "Health"
            case "transport": return Copy.zh ? "交通" : "Transport"
            case "city": return Copy.zh ? "城市" : "City"
            case "clothes": return Copy.zh ? "衣飾" : "Clothes"
            case "business": return Copy.zh ? "商務" : "Business"
            case "drama": return Copy.zh ? "影視" : "Drama"
            case "devices": return Copy.zh ? "電子" : "Devices"
            case "culture": return Copy.zh ? "文化" : "Culture"
            case "gaming": return Copy.zh ? "遊戲" : "Gaming"
            case "music": return Copy.zh ? "音樂" : "Music"
            case "network": return Copy.zh ? "網絡" : "Network"
            case "photo": return Copy.zh ? "攝影" : "Photo"
            case "sport": return Copy.zh ? "運動" : "Sport"
            case "times": return Copy.zh ? "時間" : "Time"
            case "subscriptions": return Copy.zh ? "訂閱" : "Subscriptions"
            case "nature": return Copy.zh ? "自然" : "Nature"
            case "themes": return Copy.zh ? "主題" : "Themes"
            default: return id
            }
        }
    }

    static let groups: [Group] = [
        Group(id: "financial", icons: ["wallet", "coins", "dollar", "piggy", "landmark", "trending", "card", "banknote", "receipt", "percent", "calculator", "vault"]),
        Group(id: "ecommerce", icons: ["shopping", "bag", "gift", "cart", "store", "tag", "package", "barcode"]),
        Group(id: "food", icons: ["utensils", "cup", "pizza", "icecream", "wine", "beer", "cake", "apple", "sandwich", "salad", "cookie", "soup"]),
        Group(id: "house", icons: ["home", "wrench", "zap", "broom", "sofa", "key", "lamp", "hammer", "droplets", "bed", "bath", "plug"]),
        Group(id: "animal", icons: ["paw", "bird", "fish", "cat", "dog", "rabbit", "bone"]),
        Group(id: "baby", icons: ["baby", "milk", "user"]),
        Group(id: "holiday", icons: ["plane", "tent", "ticket", "sparkles", "umbrella", "palmtree", "luggage", "ferris", "sun", "snow", "moon"]),
        Group(id: "health", icons: ["heart", "shield", "pill", "activity", "stethoscope", "pulse", "cross"]),
        Group(id: "transport", icons: ["train", "car", "bus", "bike", "ship", "fuel", "tram", "taxi", "parking"]),
        Group(id: "city", icons: ["building", "map", "factory", "hotel"]),
        Group(id: "clothes", icons: ["shirt", "glasses", "watch", "gem", "scissors"]),
        Group(id: "business", icons: ["briefcase", "file", "users", "handshake", "presentation", "scale", "gavel"]),
        Group(id: "drama", icons: ["film", "drama", "clapper", "popcorn"]),
        Group(id: "devices", icons: ["phone", "laptop", "tv", "headphones", "speaker", "printer", "battery", "tablet", "cpu"]),
        Group(id: "culture", icons: ["graduation", "book", "palette", "library", "church"]),
        Group(id: "gaming", icons: ["gamepad", "dice", "puzzle", "joystick"]),
        Group(id: "music", icons: ["music", "mic", "disc", "radio", "guitar"]),
        Group(id: "network", icons: ["wifi", "globe", "signal", "cloud", "mail", "share"]),
        Group(id: "photo", icons: ["camera", "image", "aperture"]),
        Group(id: "sport", icons: ["trophy", "medal", "run", "dumbbell"]),
        Group(id: "times", icons: ["clock", "calendar", "hourglass", "timer", "alarm", "bell"]),
        Group(id: "subscriptions", icons: ["repeat", "newspaper", "podcast", "play", "crown", "rss"]),
        Group(id: "nature", icons: ["leaf", "tree", "mountain", "flower", "waves"]),
        Group(id: "themes", icons: ["pen", "highlighter", "chart", "candle", "atom", "orbit", "flame", "wand", "star", "clover", "sprout", "sailboat", "pie", "bars", "cards", "more"]),
    ]

    static var allNames: [String] { groups.flatMap(\.icons) }

    static func symbol(_ name: String) -> String {
        switch name {
        case "activity": return "figure.walk"
        case "alarm": return "alarm.fill"
        case "aperture": return "camera.aperture"
        case "apple": return "apple.logo"
        case "atom": return "circle.hexagonpath"
        case "baby": return "figure.and.child.holdinghands"
        case "bag": return "bag.fill"
        case "banknote": return "banknote.fill"
        case "barcode": return "barcode"
        case "bars": return "chart.bar.fill"
        case "bath": return "shower.fill"
        case "battery": return "battery.100"
        case "bed": return "bed.double.fill"
        case "beer": return "mug.fill"
        case "bell": return "bell.fill"
        case "bike": return "bicycle"
        case "bird": return "leaf.fill"
        case "bolt": return "bolt.fill"
        case "bone": return "pawprint"
        case "book": return "book.fill"
        case "briefcase": return "briefcase.fill"
        case "broom": return "paintbrush.fill"
        case "building": return "building.2.fill"
        case "bus": return "bus.fill"
        case "cake": return "birthday.cake.fill"
        case "calculator": return "plus.forwardslash.minus"
        case "calendar": return "calendar"
        case "camera": return "camera.fill"
        case "candle": return "chart.bar.xaxis"
        case "car": return "car.fill"
        case "card": return "creditcard.fill"
        case "cards": return "rectangle.stack.fill"
        case "cart": return "cart.fill"
        case "cat": return "pawprint.fill"
        case "chart": return "chart.xyaxis.line"
        case "church": return "building.columns.fill"
        case "clapper": return "film.fill"
        case "clock": return "clock.fill"
        case "cloud": return "cloud.fill"
        case "clover": return "leaf.circle.fill"
        case "coffee": return "cup.and.saucer.fill"
        case "coins": return "centsign.circle.fill"
        case "cookie": return "circle.hexagongrid.fill"
        case "cpu": return "cpu"
        case "cross": return "cross.case.fill"
        case "crown": return "star.fill"
        case "cup": return "cup.and.saucer.fill"
        case "dice": return "dice.fill"
        case "disc": return "opticaldisc.fill"
        case "dog": return "pawprint.fill"
        case "dollar": return "dollarsign.circle.fill"
        case "drama": return "theatermasks.fill"
        case "droplets": return "drop.fill"
        case "dumbbell": return "figure.strengthtraining.traditional"
        case "factory": return "building.2.crop.circle.fill"
        case "ferris": return "star.circle.fill"
        case "file": return "doc.fill"
        case "film": return "film.fill"
        case "fish": return "water.waves"
        case "flame": return "flame.fill"
        case "flower": return "camera.macro"
        case "fuel": return "fuelpump.fill"
        case "gamepad": return "gamecontroller.fill"
        case "gavel": return "hammer.fill"
        case "gem": return "diamond.fill"
        case "gift": return "gift.fill"
        case "glasses": return "eyeglasses"
        case "globe": return "globe"
        case "graduation": return "graduationcap.fill"
        case "graduationcap": return "graduationcap.fill"
        case "guitar": return "music.note"
        case "hammer": return "hammer.fill"
        case "handshake": return "person.2.fill"
        case "headphones": return "headphones"
        case "health": return "heart.fill"
        case "heart": return "heart.fill"
        case "highlighter": return "highlighter"
        case "home": return "house.fill"
        case "hotel": return "building.fill"
        case "hourglass": return "hourglass"
        case "house": return "house.fill"
        case "icecream": return "snowflake"
        case "image": return "photo.fill"
        case "joystick": return "gamecontroller.fill"
        case "key": return "key.fill"
        case "lamp": return "lamp.desk.fill"
        case "landmark": return "building.columns.fill"
        case "laptop": return "laptopcomputer"
        case "leaf": return "leaf.fill"
        case "library": return "books.vertical.fill"
        case "luggage": return "bag.fill"
        case "mail": return "envelope.fill"
        case "map": return "map.fill"
        case "medal": return "medal.fill"
        case "mic": return "mic.fill"
        case "milk": return "cup.and.saucer.fill"
        case "moon": return "moon.fill"
        case "more": return "ellipsis"
        case "mountain": return "triangle.fill"
        case "music": return "music.note"
        case "newspaper": return "newspaper.fill"
        case "orbit": return "circle.circle"
        case "package": return "shippingbox.fill"
        case "palette": return "paintpalette.fill"
        case "palmtree": return "leaf.fill"
        case "parking": return "parkingsign.circle.fill"
        case "paw": return "pawprint.fill"
        case "pen": return "pencil"
        case "percent": return "percent"
        case "phone": return "iphone"
        case "pie": return "chart.pie.fill"
        case "piggy": return "banknote.fill"
        case "pill": return "pills.fill"
        case "pizza": return "fork.knife.circle.fill"
        case "plane": return "airplane"
        case "play": return "play.circle.fill"
        case "plug": return "powerplug.fill"
        case "podcast": return "headphones"
        case "popcorn": return "film.fill"
        case "presentation": return "person.wave.2.fill"
        case "printer": return "printer.fill"
        case "pulse": return "waveform.path.ecg"
        case "puzzle": return "puzzlepiece.fill"
        case "rabbit": return "hare.fill"
        case "radio": return "radio.fill"
        case "receipt": return "receipt"
        case "repeat": return "arrow.triangle.2.circlepath"
        case "rss": return "dot.radiowaves.up.forward"
        case "run": return "figure.run"
        case "sailboat": return "sailboat.fill"
        case "salad": return "leaf.fill"
        case "sandwich": return "takeoutbag.and.cup.and.straw.fill"
        case "scale": return "scalemass.fill"
        case "scissors": return "scissors"
        case "share": return "square.and.arrow.up"
        case "shield": return "shield.fill"
        case "ship": return "ferry.fill"
        case "shirt": return "tshirt.fill"
        case "shopping": return "bag.fill"
        case "signal": return "antenna.radiowaves.left.and.right"
        case "snow": return "snowflake"
        case "sofa": return "sofa.fill"
        case "soup": return "flame.fill"
        case "sparkles": return "sparkles"
        case "speaker": return "hifispeaker.fill"
        case "sprout": return "leaf.arrow.triangle.circlepath"
        case "star": return "star.fill"
        case "stethoscope": return "cross.case.fill"
        case "store": return "bag.fill"
        case "sun": return "sun.max.fill"
        case "tablet": return "ipad"
        case "tag": return "tag.fill"
        case "taxi": return "car.fill"
        case "tent": return "house.fill"
        case "ticket": return "ticket.fill"
        case "timer": return "timer"
        case "train": return "tram.fill"
        case "tram": return "tram.fill"
        case "tree": return "leaf.fill"
        case "trending": return "chart.line.uptrend.xyaxis"
        case "trophy": return "trophy.fill"
        case "tv": return "tv.fill"
        case "umbrella": return "umbrella.fill"
        case "user": return "person.fill"
        case "users": return "person.2.fill"
        case "utensils": return "fork.knife"
        case "utensils-crossed": return "fork.knife"
        case "vault": return "lock.rectangle.stack.fill"
        case "wallet": return "wallet.pass.fill"
        case "wand": return "wand.and.stars"
        case "watch": return "applewatch"
        case "waves": return "water.waves"
        case "wifi": return "wifi"
        case "wine": return "wineglass.fill"
        case "wrench": return "wrench.fill"
        case "zap": return "bolt.fill"
        default: return "circle.grid.2x2.fill"
        }
    }
}

/// Grouped icon grid matching web `IconGrid` (category editor / picker).
struct CategoryIconPicker: View {
    @Binding var selection: String
    var body: some View {
        let _ = Copy.zh
        VStack(alignment: .leading, spacing: 14) {
            ForEach(CategoryIcons.groups) { group in
                VStack(alignment: .leading, spacing: 6) {
                    Text(group.title)
                        .font(.system(size: 11, weight: .semibold))
                        .textCase(.uppercase)
                        .foregroundStyle(Ink.muted)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                        ForEach(group.icons, id: \.self) { name in
                            Button { selection = name } label: {
                                Image(systemName: CategoryIcons.symbol(name))
                                    .font(.system(size: 16))
                                    .frame(width: 36, height: 36)
                                    .background(selection == name ? Ink.accentSoft : Ink.elevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .foregroundStyle(selection == name ? Ink.accent : Ink.foreground)
                            }
                            .buttonStyle(PressStyle())
                            .accessibilityLabel(name)
                        }
                    }
                }
            }
        }
    }
}

