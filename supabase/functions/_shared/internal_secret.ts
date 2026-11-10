// Callers the database schedules (pg_cron → net.http_post) prove themselves with x-internal-secret:
// the anon key ships inside the app, so the gateway's JWT check alone lets anyone in.
export function hasInternalSecret(req: Request, expected: string): boolean {
    const given = req.headers.get("x-internal-secret");
    if (given === null || given.length !== expected.length) return false;
    let diff = 0;
    for (let i = 0; i < expected.length; i++) {
        diff |= given.charCodeAt(i) ^ expected.charCodeAt(i);
    }
    return diff === 0;
}
