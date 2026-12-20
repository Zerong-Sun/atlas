import { MethodActivity } from "./culture/MethodActivity";
import { CultureExperience } from "./culture/CultureExperience";
import { StyleSheet, View } from "react-native";
import type { ReactNode } from "react";
import { getMethodExperience, METHOD_HOW_TO, METHOD_STORIES } from "@atlas/method-data";
import { Text } from "@/components/ui/Text";
import { colors, radius, spacing } from "@/constants/theme";

type Props = {
  methodId: string;
  activityKey?: string | number | null;
  kicker?: string;
  title: string;
  description?: ReactNode;
};

export function MethodHero({ methodId, kicker, title, description, activityKey }: Props) {
  const experience = getMethodExperience(methodId);

  return (
    <>
    <View style={[styles.wrap, { borderColor: experience.accentColor }]}>
      <Text style={[styles.glyph, { color: experience.accentColor }]}>{experience.glyph}</Text>
      <View style={styles.content}>
        {kicker ? (
          <Text variant="caption" muted style={styles.kicker}>
            {kicker}
          </Text>
        ) : null}
        <Text variant="title">{title}</Text>
        {description ? (
          <Text variant="body" muted style={styles.desc}>
            {description}
          </Text>
        ) : null}
      </View>
    </View>
    <CultureExperience methodId={methodId} />
    {METHOD_STORIES[methodId] ? <View style={styles.story}><Text variant="label" gold>看个例子</Text><Text variant="body">{METHOD_STORIES[methodId]}</Text></View> : null}
    {METHOD_HOW_TO[methodId] ? <View style={styles.story}><Text variant="label" gold>试着做一次</Text>{METHOD_HOW_TO[methodId].map((step, index) => <View key={step} style={styles.guideRow}><Text variant="caption" gold style={styles.guideNumber}>{index + 1}</Text><Text variant="body" style={styles.guideText}>{step}</Text></View>)}</View> : null}
    <MethodActivity methodId={methodId} activityKey={activityKey} />
    </>
  );
}

const styles = StyleSheet.create({
  wrap: {
    flexDirection: "row",
    gap: spacing.md,
    padding: spacing.lg,
    backgroundColor: colors.surface,
    borderRadius: radius.lg,
    borderWidth: 1,
    marginBottom: spacing.lg,
  },
  glyph: { fontSize: 36, lineHeight: 42 },
  content: { flex: 1, gap: spacing.xs },
  kicker: { letterSpacing: 1 },
  desc: { marginTop: spacing.xs },
  story: { padding: spacing.md, marginBottom: spacing.md, gap: spacing.xs, borderRadius: radius.md, borderWidth: 1, borderColor: colors.border, backgroundColor: colors.surface },
  guideRow: { flexDirection: "row", alignItems: "flex-start", gap: spacing.sm, paddingTop: spacing.sm },
  guideNumber: { width: 22, textAlign: "center" },
  guideText: { flex: 1 },
});
