# Shared design system

## Direction
PRANI DOCTOR uses calm clinical-green with warm farmer-friendly neutrals. Mobile-first, content-led, low-bandwidth aware. User app emphasizes reassurance and care; partner app emphasizes work queue and operational clarity.

## Tokens
- Primary: `#0B6B57`; primary container `#D8F3E8`; accent harvest `#F2A93B`.
- Ink: `#17211D`; muted `#5D6B65`; surface `#FFFFFF`; canvas `#F6F8F6`.
- Semantic: success `#18794E`, warning `#8A5A00`, error `#B3261E`, info `#245B9E`.
- Dark mode: desaturated tonal variants; verify contrast separately.
- Spacing: 4, 8, 12, 16, 24, 32, 40.
- Radius: 8 inputs, 12 cards, 20 sheets, pill only for tags.
- Elevation: flat canvas; cards 1; dialogs 3.

## Type
Bangla-capable font family selected at implementation after font licensing check. Material roles: display 32/40, headline 24/32, title 18/26, body 16/24, label 14/20, caption 12/18. Never make body text smaller than 14; primary reading target 16.

## Components
Buttons min 48dp height; primary filled, secondary outlined, tertiary text. Inputs have visible labels, helper/error text, semantic keyboard type. Cards use icon + title + supporting value + action. Status chips include text and icon. Use one consistent outlined SVG icon family; no emoji icons.

## Navigation
User bottom nav: Home, Services, Inbox, Settings. Partner: Dashboard, Work, Customers/Tasks, Profile; exact tabs vary by role. Keep ≤5 tabs. Preserve safe-area padding.

## States
Skeleton for >1s loads; empty states explain next action; errors name problem + retry/help; offline banner uses text/icon; dialogs confirm destructive actions; bottom sheets have visible close/back and drag alternative.

## Accessibility
Contrast ≥4.5:1 normal text; 48dp targets; semantic labels; text scaling; color plus icon/text; reduced motion; focus order; Bengali expansion tested.
