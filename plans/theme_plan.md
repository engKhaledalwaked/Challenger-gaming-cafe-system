# Gaming Cafe Theme Implementation Plan

## Objective
Improve UI design for a gaming cafe app with a modern Neon/Cyberpunk theme, while preserving the current theme as an option called "الثيم" in settings.

## Architecture Overview

```mermaid
flowchart TB
    subgraph Core
        AT[AppTheme.dart] --> GamingNeonTheme
        AT --> CurrentDarkTheme
    end
    
    subgraph State
        AS[AppStore] --> ThemeState
        ThemeState -->|saves to| DB[(Database)]
    end
    
    subgraph UI
        CA[ChallengerApp] --> SP[Settings Page]
        CA --> HP[Home Page]
        CA --> BP[Booking Page]
        CA --> CP[Cashier Page]
        CA --> RP[Reports Page]
        
        SP -->|theme selection| TSW[ThemeSelector Widget]
    end
```

## Theme Design Specification

### Current Theme (Preserved as Option 1)
- **Name**: الثيم العادي / Default
- **Colors**: Teal primary (#4DB6AC), Green secondary (#8BC34A)
- **Style**: Clean, minimal dark theme

### New Gaming Theme (Option 2)
- **Name**: ثيم الجيمنج / Gaming Theme
- **Style**: Neon/Cyberpunk with glowing effects

#### Color Palette
| Element | Color | Hex |
|---------|-------|-----|
| Background | Deep Dark | #0D0D0D |
| Surface | Dark Gray | #1A1A2E |
| Surface Elevated | Card Dark | #16213E |
| Primary | Cyan Neon | #00F5FF |
| Secondary | Magenta Neon | #FF00FF |
| Accent | Electric Purple | #9D4EDD |
| Warning | Neon Orange | #FF6B35 |
| Danger | Neon Red | #FF0055 |
| Text Primary | White | #FFFFFF |
| Text Secondary | Light Gray | #B8B8B8 |

#### Visual Effects
- Neon glow effects on primary elements
- Gradient borders on cards
- Subtle animated pulse on active elements
- Custom gaming-inspired icons

## Implementation Steps

### Step 1: Update AppTheme.dart
- Add `GamingNeonTheme` class with new color scheme
- Add `ThemeType` enum (default, gaming)
- Add `AppThemeType` extension to handle theme switching
- Preserve `AppStatusColors` extension for both themes

### Step 2: Update AppStore
- Add `currentTheme` field with `ThemeType` enum
- Update `_applySettingsRow()` to load theme preference
- Add `_saveThemePreference()` method
- Add theme persistence to database schema

### Step 3: Update ChallengerApp
- Make theme dynamic based on AppStore state
- Add `themeMode` parameter to MaterialApp

### Step 4: Create ThemeSelector Widget
- Visual theme preview cards
- One-click theme switching
- Immediate UI update on selection

### Step 5: Update Settings Page
- Add new "الثيم" section
- Include ThemeSelector widget
- Password protection for theme changes

### Step 6: UI Component Updates (Gaming Theme)
Apply gaming theme to these common elements:
- Cards with neon border glow
- Buttons with gradient backgrounds
- AppBar with subtle gradient
- Active/inactive status indicators
- Icons with neon tints

## Files to Modify
1. `lib/core/theme/app_theme.dart` - Add gaming theme
2. `lib/state/app_store.dart` - Add theme state
3. `lib/app/challenger_app.dart` - Dynamic theming
4. `lib/features/settings/settings_page.dart` - Theme selector UI

## Database Schema Addition
```sql
ALTER TABLE app_settings ADD COLUMN theme_type TEXT DEFAULT 'default';
```

## Testing Checklist
- [ ] Theme persists after app restart
- [ ] Both themes render correctly
- [ ] Settings password protection works
- [ ] No functionality changes to booking/cashier/reports
- [ ] Responsive layout works in both themes