import "./globals.css";
import Link from "next/link";
export const metadata = { title: "Cutie Meow | Friendship & Live Chat", description: "Meet friends, chat and connect safely." };
export default function RootLayout({children}:{children:React.ReactNode}) {
 return <html lang="en"><body><header className="nav"><Link className="logo" href="/">🐱 Cutie Meow</Link><nav className="navlinks"><Link href="/discover">Discover</Link><Link href="/wallet">Wallet</Link><Link href="/chat">Chat</Link><Link href="/video">Video</Link><Link href="/account">Account</Link></nav></header>{children}<footer className="shell muted" style={{textAlign:"center",paddingBottom:32}}>Cutie Meow · Be kind, be safe · <Link href="/safety">Safety & policies</Link></footer></body></html>;
}