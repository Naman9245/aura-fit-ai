// Checks the built site (out/) has what Google Play and Google sign-in
// need: a privacy policy, terms and an account deletion page, each linked
// from every page's footer, with the spaces between their words. With
// --published, also checks the real contact address is in, not the
// placeholder.
//
//   npm run build && node scripts/check-pages.mjs [--published]
import { existsSync, readFileSync } from "node:fs";

const pages = ["privacy", "terms", "delete-account"];
const problems = [];

for (const page of ["", ...pages]) {
  const file = `out/${page ? `${page}/` : ""}index.html`;
  if (!existsSync(file)) {
    problems.push(`${file} is missing`);
    continue;
  }
  const html = readFileSync(file, "utf8");
  for (const linked of pages) {
    if (!new RegExp(`href="[^"]*/${linked}/"`).test(html)) {
      problems.push(`${file} doesn't link to /${linked}/`);
    }
  }
  // The compiler drops the space between a tag, or a {value}, and a text of
  // more than one line with an &apos; in it. {" "} after the tag keeps it.
  const text = html
    .replace(/<script[^]*?<\/script>/g, "")
    .replaceAll("<!-- -->", "");
  for (const [stuck] of text.matchAll(
    /[^<>]{0,20}(<\/(strong|a)>|AURA FIT AI)[a-zA-Z(][^<]{0,15}/g,
  )) {
    problems.push(`${file} has words stuck together: ${stuck}`);
  }
  if (process.argv.includes("--published") && html.includes("contact@example.com")) {
    problems.push(`${file} still has the placeholder contact address`);
  }
}

if (problems.length > 0) {
  console.error(problems.join("\n"));
  process.exit(1);
}
console.log(`All ${pages.length} pages are built and linked from every page.`);
