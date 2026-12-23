import { NextRequest, NextResponse } from "next/server";

// Optional HTTP Basic auth: enabled when APP_PASSWORD is set.
export function middleware(req: NextRequest) {
  const password = process.env.APP_PASSWORD;
  if (!password) return NextResponse.next();
  const [scheme, encoded] = (req.headers.get("authorization") ?? "").split(" ");
  if (scheme === "Basic" && encoded) {
    try {
      const decoded = atob(encoded);
      if (decoded.slice(decoded.indexOf(":") + 1) === password) return NextResponse.next();
    } catch {}
  }
  return new NextResponse("Authentication required", { status: 401, headers: { "WWW-Authenticate": 'Basic realm="RatioSplit"' } });
}

export const config = { matcher: ["/((?!_next/static|icons/|manifest.json).*)"] };
