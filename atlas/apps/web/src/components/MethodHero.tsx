import { CultureExperience } from "./culture/CultureExperience";
import { useEffect, type CSSProperties, type ReactNode } from "react";
import { getMethodExperience, methodExperienceStyle } from "@/data/methodExperiences";
import { METHOD_HOW_TO, METHOD_STORIES } from "@atlas/method-data";
import { playMethodSound, unlockAudio } from "@/lib/methodSounds";
import "./method-how-to.css";

type Props = {
  methodId: string;
  kicker?: string;
  title: string;
  description?: ReactNode;
  className?: string;
};

export function MethodHero({ methodId, kicker, title, description, className = "" }: Props) {
  const experience = getMethodExperience(methodId);

  useEffect(() => {
    unlockAudio();
    playMethodSound(methodId, "enter");
  }, [methodId]);

  const style = {
    ...methodExperienceStyle(experience),
    "--method-glyph": `"${experience.glyph}"`,
  } as CSSProperties;

  return (
    <>
    <section
      className={`method-experience-hero method-motion--${experience.motion} ${className}`.trim()}
      style={style}
      aria-label={title}
    >
      <div className="method-experience-hero__backdrop" aria-hidden />
      <div className="method-experience-hero__glyph" aria-hidden>
        {experience.glyph}
      </div>
      <div className="method-experience-hero__content">
        {kicker && <p className="method-kicker">{kicker}</p>}
        <h1>{title}</h1>
        {description && <p>{description}</p>}
      </div>
    </section>
    <CultureExperience methodId={methodId} />
    {METHOD_STORIES[methodId] && <aside className="method-teaching-story" aria-label={`${title}的小故事`}><strong>看个例子</strong><p>{METHOD_STORIES[methodId]}</p></aside>}
    {METHOD_HOW_TO[methodId] && <section className="method-how-to" aria-label={`${title}操作教学`}><h2>试着做一次</h2><ol>{METHOD_HOW_TO[methodId].map((step, index) => <li key={step}><b>{["准备", "动手", "读一读"][index]}</b><span>{step}</span></li>)}</ol></section>}
    </>
  );
}
