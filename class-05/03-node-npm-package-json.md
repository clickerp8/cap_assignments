# Class 5, Topic 3: Node.js, npm and `package.json`

[← Topic 2: Just enough JavaScript](02-just-enough-javascript.md) · [All topics](README.md) · [Next: Topic 4: Our first event handler, numbering new claims →](04-first-event-handler.md)


**New terms**
- **Node.js:** the program that runs JavaScript on your laptop or a server, outside the browser. CAP runs on it.
- **npm:** the tool that downloads ready-made code (packages) for Node.js. It comes with Node.js.
- **Package:** a bundle of code someone else wrote, such as `@sap/cds` (CAP itself).
- **`package.json`:** the project's ID card. It lists the project's name, the packages it needs and its settings.
- **`node_modules`:** the folder where npm puts the downloaded packages.
- **`import`:** the line that loads a package into our file so we can use it.

---

## 3.1 The big picture

```
 package.json        "I need @sap/cds and @cap-js/sqlite"
      |
   npm install       downloads them from the internet (npmjs.com)
      |
 node_modules/       the downloaded code lives here
      |
 import cds from '@sap/cds'    our file loads it
      |
 node / cds watch    Node.js runs it all
```

> SAP pros: `package.json` is a bit like a software component's dependency list, and `npm install` is like importing a transport with everything it needs.

## 3.2 Check your tools

In the terminal (inside `expense-claims`):

```bash
node -v
npm -v
```

Result (your numbers may be higher):

```
v24.x.x
10.x.x
```

## 3.3 Read `package.json`

Open `package.json`:

```json
{
  "name": "expense-claims",
  "version": "1.0.0",
  "type": "module",
  "dependencies": {
    "@sap/cds": "^10"
  },
  "devDependencies": {
    "@cap-js/sqlite": "^3"
  },
  "scripts": {
    "start": "cds-serve"
  },
  "private": true
}
```

| Line | What it means |
| --- | --- |
| `"type": "module"` | Our JavaScript files use the modern `import` style. |
| `dependencies` | Packages the app needs to run. `@sap/cds` is CAP. |
| `devDependencies` | Packages needed only on your laptop. SQLite is our local test database. |
| `"^10"` | "Version 10, or any newer 10.x". The `^` allows small updates. |
| `scripts` | Short commands. `npm start` runs `cds-serve`. |

## 3.4 See what npm installed

```bash
npm ls --depth=0
```

Result:

```
expense-claims@1.0.0
+-- @cap-js/sqlite@3.1.3
`-- @sap/cds@10.2.3
```

We asked for 2 packages. Now open the `node_modules` folder: there are about 70 folders. Our 2 packages need other packages, and npm downloaded those too.

> Never edit or commit `node_modules`. If it breaks, delete it and run `npm install` again. The `.gitignore` file already keeps it out of Git.

## 3.5 Hands-on: `import`

Create **`try-import.js`** in the project root:

```js
import cds from '@sap/cds'
console.log('CAP version:', cds.version)
```

Run it:

```bash
node try-import.js
```

Result: `CAP version: 10.2.3` (or newer)

`import cds from '@sap/cds'` means: "load the package `@sap/cds` from `node_modules`, and call it `cds` in this file". Every CAP handler file starts with this line.

## 3.6 Hands-on: why not `require`?

Many examples on the internet use the older style. Change the file to:

```js
const cds = require('@sap/cds')
console.log(cds.version)
```

Run `node try-import.js` again:

```
ReferenceError: require is not defined in ES module scope, you can use import instead
```

Because of `"type": "module"` in `package.json`, our project uses `import`. If you copy an old example (or Claude gives you one) with `require`, change it to `import`.

| Old style (CommonJS) | Our style (ES modules) |
| --- | --- |
| `const cds = require('@sap/cds')` | `import cds from '@sap/cds'` |
| `module.exports = ...` | `export default ...` |

Delete `try-import.js` when you're done.

---

**Common mistakes**
- **Node.js too old:** CAP 10 needs Node.js 22.12 or newer. Install Node.js 24 LTS.
- **"Cannot find package '@sap/cds'"**: you didn't run `npm install`, or you're in the wrong folder.
- **Running commands outside the project folder:** `npm ls` shows nothing useful. `cd expense-claims` first.
- **Copying `require` code into our project:** "require is not defined". Use `import`.
- **Copying `node_modules` to a friend or into a zip:** it's huge. Share the project without it; they run `npm install`.

---

[← Topic 2: Just enough JavaScript](02-just-enough-javascript.md) · [All topics](README.md) · [Next: Topic 4: Our first event handler, numbering new claims →](04-first-event-handler.md)
