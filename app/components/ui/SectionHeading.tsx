import React from "react";

type SectionHeadingProps = {
    title: string;
    description: string;
}

export default function SectionHeading({
    title,
    description,
}: SectionHeadingProps) {
    return (
        <div className="md-8 text-center">
            <h2 className="font-display text-3xl">
                {title}
                </h2>

            {description &&(
                <p className="mt-2 text-white/70">
                    {description}
                </p>
            )}
        </div>
    )
}