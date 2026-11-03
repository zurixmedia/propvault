export default function ListingWizardHeader({ currentStep = 1 }: { currentStep?: number }) {
  const steps = [
    { number: 1, label: "Property Info" },
    { number: 2, label: "Media" },
    { number: 3, label: "Review" },
  ];

  return (
    <div className="flex items-center gap-0 mb-8">
      {steps.map((step, index) => {
        const isActive = step.number === currentStep;
        const isDone = step.number < currentStep;
        const isLast = index === steps.length - 1;

        return (
          <div key={step.number} className="flex items-center">
            {/* Circle + label */}
            <div className="flex flex-col items-center gap-1.5">
              <div
                className={`flex h-8 w-8 items-center justify-center rounded-full border-2 text-sm font-bold transition-colors ${
                  isActive || isDone
                    ? "border-[#1a3d2b] bg-[#1a3d2b] text-white"
                    : "border-[#c8c4bb] bg-white text-[#9a9289]"
                }`}
              >
                {isDone ? (
                  <svg className="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2.5} d="M5 13l4 4L19 7" />
                  </svg>
                ) : (
                  step.number
                )}
              </div>
              <span
                className={`text-xs font-medium whitespace-nowrap ${
                  isActive ? "text-[#1a3d2b] font-semibold" : "text-[#69777a]"
                }`}
              >
                {step.label}
              </span>
            </div>

            {/* Connector dashes */}
            {!isLast && (
              <div className="mx-3 mb-5 flex items-center gap-0.5">
                {[0, 1, 2, 3, 4].map((i) => (
                  <div
                    key={i}
                    className={`h-px w-4 ${
                      step.number < currentStep ? "bg-[#1a3d2b]" : "bg-[#d6d0c4]"
                    }`}
                  />
                ))}
              </div>
            )}
          </div>
        );
      })}
    </div>
  );
}
