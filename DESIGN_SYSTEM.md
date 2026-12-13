# iOS Trading — Design System

## 1. Визуальная концепция
Референс: предоставленный скриншот. Стиль — премиальный dark fintech: глубокий сине-чёрный фон, многослойные синие поверхности, ледяные голубые акценты, компактная типографика, мягкие границы. Все HEX, размеры и параметры ниже — реконструкция по изображению, а не извлечённые исходные токены. Рекламные 3D-объекты и внешние фоны мокапов не являются частью интерфейса.

## 2. Цветовые токены
| Token | HEX | Назначение |
|---|---|---|
| background | #0B1420 | Основной фон |
| surface | #142337 | Карточки |
| surfaceRaised | #1B3048 | Выделенные карточки |
| surfaceSelected | #355574 | Активные сегменты |
| border | #293D52 | Тонкие границы |
| primary | #A8CFFF | Основное действие |
| primaryEnd | #82B1F1 | Нижняя точка градиента |
| onPrimary | #102744 | Текст CTA |
| textPrimary | #F1F5FC | Заголовки и значения |
| textSecondary | #A2B3C8 | Вторичный текст |
| textMuted | #8195AE | Подписи |
| positive | #83DCC0 | Рост, прибыль |
| negative | #F095A4 | Падение, убыток |
| positiveSurface | #173D36 | Higher |
| negativeSurface | #402B3A | Lower |
| chartGrid | #26384B | Сетка графика |

Основной CTA: вертикальный градиент #C3E0FF → #82B1F1. Выделенная карточка: #223C59 → #14263B. Фон преимущественно матовый, без сплошного glassmorphism. Цвет не должен быть единственным индикатором состояния.

## 3. Типографика
Использовать системный SF Pro через SwiftUI `.system`. Для котировок и сумм — `.monospacedDigit()`.

| Стиль | Размер pt | Weight |
|---|---:|---|
| Screen title | 28 | semibold |
| Asset title | 23 | semibold |
| Hero metric | 40 | semibold |
| Price | 22 | semibold |
| Section title | 17 | semibold |
| Body | 15 | regular |
| Button | 15 | semibold |
| Caption | 12 | regular |
| Tab label | 11 | medium |

Поддерживать Dynamic Type; не фиксировать высоту текстовых блоков при увеличенном шрифте.

## 4. Геометрия и сетка
- Базовый шаг: 4 pt. Отступы: 4, 8, 12, 16, 20, 24, 32.
- Горизонтальные поля экрана: 16 pt; между секциями: 20 pt.
- Карточки: padding 12–16 pt, radius 14 pt; поля ввода: radius 10–12 pt.
- Основная кнопка: высота минимум 48 pt, radius 13 pt.
- Чипы: radius 10 pt; бейджи: capsule.
- Граница: 1 pt, белый с opacity 0.06–0.10 либо border token.
- Минимальная область касания 44×44 pt. Учитывать safe area, Dynamic Island и Home Indicator.
- Иконки SF Symbols: 18–22 pt, medium; подписи вторичны.

## 5. Компоненты
### Header
Название экрана слева, справа компактный capsule Demo с зелёной точкой и балансом/chevron. Не рисовать системный status bar вручную.

### Asset card
Синий градиент, иконка валюты или sparkle в квадрате 36×36, название EUR/USD, подпись Euro / US Dollar, справа Change. Нижняя строка баланса отделена тонкой линией.

### Primary button
Ледяной голубой градиент, тёмный текст, sparkle слева и chevron справа при необходимости. Disabled: приглушённый цвет; loading: ProgressView; pressed: scale 0.98. Без чрезмерного свечения.

### Segmented control
Тёмный контейнер radius 10, выбранный сегмент #355574, остальные прозрачные. Высота 36–44 pt. Применение: Setup / Live session, Forex / Crypto / Stocks / Indices, количество сделок.

### Input tile
Подпись 12 pt сверху, значение 15 pt снизу, chevron справа. Фон surface, граница border. Две плитки равной ширины для Amount и Expiration.

### Market row
Иконка валюты 32×32, тикер и расшифровка слева, цена и payout справа. Числа выровнены по правому краю. Выбранная строка — surfaceRaised с голубоватой границей. Высота около 56 pt.

### Trade chart
Свечной график на тёмном фоне, тонкая сетка, зелёные/розовые свечи, ось цен справа, время снизу. Горизонтальная пунктирная линия текущей цены и голубая метка. Таймфреймы 1m / 5m / 15m / 1h. Высота адаптивная, ориентир 260–340 pt. Использовать Canvas или Swift Charts с RectangleMark и RuleMark. Не имитировать реальные котировки случайными данными без маркировки Demo.

### Trade direction buttons
Две равные кнопки Higher и Lower: positiveSurface и negativeSurface, соответствующий цвет текста. Не использовать яркие заливки на весь экран.

### Bottom navigation
Четыре вкладки: Trade (chart.bar.xaxis), Markets (square.grid.2x2), AI (sparkles), Activity (clock). Плавающая тёмно-синяя capsule с тонкой границей, активная вкладка на светлее-синей подложке. Высота около 64 pt плюс safe area; равные зоны касания. Использовать safeAreaInset.

### Session progress
Статус Running в зелёном capsule, крупный счётчик завершённых сделок, тонкий progress bar, карточка текущей сделки, список закрытых сделок. Ошибки и остановка должны иметь текстовое обозначение.

## 6. Композиция экранов
### Trade
Header → тикер и цена → таймфреймы → свечной график → Order ticket и payout → Amount / Expiration → Higher / Lower → AI Trading CTA → Bottom navigation.

### Markets
Header → поиск → категории → заголовки Pair / Price / Payout → прокручиваемый список → Bottom navigation. Карточка Session profit на рекламном референсе выглядит как внешний декоративный оверлей; не перекрывать ею список в приложении.

### AI Trading — Setup
Header → Setup / Live session → Asset card → Session settings → Amount / Expiration → Trades per session (1 / 3 / 5) → Before starting → Total demo stake → пояснение → Start AI session → Bottom navigation.

### AI Trading — Live session
Header → сегменты → Running и счётчик → progress bar → Current trade → Closed trades → Bottom navigation. Правый референс обрезан, поэтому невидимые элементы не считаются установленными требованиями.

## 7. SwiftUI implementation
```swift
import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 255) / 255,
                  green: Double((hex >> 8) & 255) / 255,
                  blue: Double(hex & 255) / 255)
    }
}

enum DS {
    static let background = Color(hex: 0x0B1420)
    static let surface = Color(hex: 0x142337)
    static let raised = Color(hex: 0x1B3048)
    static let selected = Color(hex: 0x355574)
    static let border = Color(hex: 0x293D52)
    static let text = Color(hex: 0xF1F5FC)
    static let secondary = Color(hex: 0xA2B3C8)
    static let positive = Color(hex: 0x83DCC0)
    static let negative = Color(hex: 0xF095A4)
    static let onPrimary = Color(hex: 0x102744)
    static let primary = LinearGradient(
        colors: [Color(hex: 0xC3E0FF), Color(hex: 0x82B1F1)],
        startPoint: .top, endPoint: .bottom)
    static let radius: CGFloat = 14
    static let gutter: CGFloat = 16
}

struct TradingPrimaryStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, weight: .semibold))
            .foregroundStyle(DS.onPrimary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 12)
            .background(DS.primary, in: RoundedRectangle(cornerRadius: 13))
            .opacity(enabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}
```

Рекомендуемая структура: DesignSystem/Tokens.swift, Components/{PrimaryButton,SurfaceCard,SegmentedPicker,AssetRow,InputTile,TradingTabBar,CandleChart}.swift, Screens/{Trade,Markets,AISetup,AILive,Activity}.swift. Использовать общие токены, а не локальные произвольные цвета. Dark appearance задавать на корневом уровне. Анимации 150–250 ms, учитывать Reduce Motion. Проверить VoiceOver, контраст, большие размеры шрифта, маленькие и большие iPhone.

## 8. Критерии визуальной приёмки
- Интерфейс тёмно-синий, а не чисто чёрный или фиолетовый.
- Голубой CTA — главный акцент, зелёный и розовый зарезервированы для торговых состояний.
- Карточки отличаются от фона умеренно; границы тонкие, без тяжёлых теней.
- Компактная иерархия, ровное выравнивание чисел, единые радиусы.
- Навигация в нижней capsule, активная вкладка явно выделена.
- Никаких рекламных 3D-объектов внутри рабочих экранов.
- Demo обозначен явно; прибыль и котировки не выдаются за реальные без источника.
- Сравнить готовые SwiftUI previews со скриншотом. Корректировать токены по визуальному сравнению; исходный референс не содержит точных спецификаций.
