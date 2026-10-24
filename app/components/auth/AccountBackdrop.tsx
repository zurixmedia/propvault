import Image from "next/image";
import loginBackground from "@/assets/images/background/login_background.png";

export default function AccountBackdrop() {
  return (
    <>
      <Image
        src={loginBackground}
        alt=""
        fill
        priority
        sizes="100vw"
        className="-z-20 object-cover object-center"
      />
      <div
        aria-hidden="true"
        className="absolute inset-0 -z-10 bg-gradient-to-br from-[#0b1f26]/55 via-[#0b1f26]/25 to-[#0b1f26]/45"
      />
    </>
  );
}
