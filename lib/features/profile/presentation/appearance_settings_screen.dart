import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/theme/appearance_settings.dart';
import 'package:smartlearn_ai/core/theme/theme_provider.dart';
import 'package:smartlearn_ai/core/widgets/gradient_card.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';

class AppearanceSettingsScreen extends ConsumerWidget {
  const AppearanceSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appearanceSettingsProvider);
    final notifier = ref.read(appearanceSettingsProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Appearance & Theme Studio'),
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        children: [
          // Live Dynamic Preview Card
          const Text(
            'Live Interface Preview',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark
                  ? (settings.isAmoledBlack ? Colors.black : const Color(0xFF1E293B))
                  : Colors.white,
              borderRadius: BorderRadius.circular(settings.cardRadius),
              border: Border.all(
                color: isDark
                    ? (settings.isAmoledBlack ? const Color(0xFF2E2E2E) : const Color(0xFF334155))
                    : const Color(0xFFE2E8F0),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: settings.colorPreset.primary.withOpacity(0.12),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [settings.colorPreset.primary, settings.colorPreset.secondary],
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.school, color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SmartLearn AI Mobile',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                            ),
                            Text(
                              'Font: ${settings.fontChoice.label}',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: settings.colorPreset.secondary.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        settings.colorPreset.label,
                        style: TextStyle(
                          color: settings.colorPreset.secondary,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Continuous learning powered by DeepSeek R1, ChatGPT & Gemini.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {},
                        style: ElevatedButton.styleFrom(
                          backgroundColor: settings.colorPreset.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(settings.cardRadius * 0.7),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text('Primary Action', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      onPressed: () {},
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: settings.colorPreset.primary),
                        foregroundColor: settings.colorPreset.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(settings.cardRadius * 0.7),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                      ),
                      child: const Text('Outline'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Theme Mode Switcher
          const Text(
            'Theme Mode',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                _buildModeTab(
                  label: 'System',
                  icon: Icons.brightness_auto,
                  isSelected: settings.themeMode == ThemeMode.system,
                  onTap: () => notifier.setThemeMode(ThemeMode.system),
                ),
                _buildModeTab(
                  label: 'Light',
                  icon: Icons.wb_sunny_rounded,
                  isSelected: settings.themeMode == ThemeMode.light,
                  onTap: () => notifier.setThemeMode(ThemeMode.light),
                ),
                _buildModeTab(
                  label: 'Dark',
                  icon: Icons.nightlight_round,
                  isSelected: settings.themeMode == ThemeMode.dark,
                  onTap: () => notifier.setThemeMode(ThemeMode.dark),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // AMOLED Mode Switch
          GradientCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('True AMOLED Midnight Black', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: const Text('Uses pure #000000 on OLED screens for zero pixel power and ultra contrast', style: TextStyle(fontSize: 11)),
              secondary: const Icon(Icons.contrast, color: Colors.blueAccent),
              value: settings.isAmoledBlack,
              onChanged: (val) => notifier.setAmoledBlack(val),
            ),
          ),
          const SizedBox(height: 24),

          // Color Palette Presets
          const Text(
            'Color Theme Presets',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          ...AppColorPreset.values.map((preset) {
            final isSelected = settings.colorPreset == preset;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              child: AnimatedPressable(
                onTap: () => notifier.setColorPreset(preset),
                child: GradientCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [preset.primary, preset.secondary],
                          ),
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: preset.primary.withOpacity(0.4),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          preset.label,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                      if (isSelected)
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: preset.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.check, color: Colors.white, size: 16),
                        ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 24),

          // Typography Choice
          const Text(
            'Typography & Font Family',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          ...AppFontChoice.values.map((font) {
            final isSelected = settings.fontChoice == font;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              child: AnimatedPressable(
                onTap: () => notifier.setFontChoice(font),
                child: GradientCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.text_fields,
                        color: isSelected ? settings.colorPreset.primary : Colors.grey,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              font.label,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: isSelected ? settings.colorPreset.primary : null,
                              ),
                            ),
                            Text(
                              font.description,
                              style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      if (isSelected)
                        Icon(Icons.radio_button_checked, color: settings.colorPreset.primary, size: 20)
                      else
                        const Icon(Icons.radio_button_off, color: Colors.grey, size: 20),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 24),

          // Card Corner Radius
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Card Corner Radius',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              Text(
                '${settings.cardRadius.toInt()} px',
                style: TextStyle(fontWeight: FontWeight.bold, color: settings.colorPreset.primary),
              ),
            ],
          ),
          Slider(
            value: settings.cardRadius,
            min: 10.0,
            max: 30.0,
            divisions: 4,
            activeColor: settings.colorPreset.primary,
            label: '${settings.cardRadius.toInt()} px',
            onChanged: (val) => notifier.setCardRadius(val),
          ),
          const SizedBox(height: 14),

          // Animation Settings
          const Text(
            'Motion & Physics Animation',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          GradientCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tactile Touch Animations', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: const Text('Spring physics scale effect on tapping cards and buttons', style: TextStyle(fontSize: 11)),
              secondary: Icon(Icons.touch_app, color: settings.colorPreset.primary),
              value: settings.enableAnimations,
              onChanged: (val) => notifier.setEnableAnimations(val),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildModeTab({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? Colors.black87 : Colors.grey,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? Colors.black87 : Colors.grey,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
