# Class 5, Topic 4: Our first event handler, numbering new claims

[← Topic 3: Node.js, npm and `package.json`](03-node-npm-package-json.md) · [All topics](README.md) · [Next: Topic 5: `before`, `on`, `after` and the `req` object →](05-before-on-after-req.md)


**New terms**
- **Event:** something that happens to the data, such as CREATE, READ, UPDATE or DELETE.
- **Event handler:** a function that CAP runs automatically when an event happens.
- **`req` (request):** what the user asked for, and the data they sent. `req.data` holds that data.
- **`before`:** a handler that runs **before** CAP saves the data. Here we can check or change the data.

---

## 4.1 Create the handler file

Create **`srv/claim-service.js`**, next to `srv/claim-service.cds`. The name must match: CAP finds the code by the file name.

```js
import cds from '@sap/cds'

export default class ClaimService extends cds.ApplicationService {
  init() {

    // our handlers go here

    return super.init()
  }
}
```

What each line means, in simple words:
- `import cds from '@sap/cds'`: load CAP (Topic 3).
- `export default class ClaimService extends cds.ApplicationService`: "this file is the code for ClaimService, and it can do everything a normal CAP service does".
- `init() { ... }`: CAP calls this once, when the server starts. We register our handlers here.
- `return super.init()`: "now do the normal CAP start-up". Always keep it as the last line.

Save. In the `cds watch` terminal, look for the new `impl` line:

```
[cds] - serving ClaimService {
  at: [ '/odata/v4/claim' ],
  decl: 'srv/claim-service.cds:3',
  impl: 'srv/claim-service.js'
}
```

> No `impl` line? The file name or folder is wrong.

## 4.2 Hello handler

Replace `// our handlers go here` with:

```js
    this.before('CREATE', 'Claims', (req) => {
      console.log('>>> New claim arriving:', req.data.title)
    })
```

Read it as a sentence: "**Before** you **CREATE** a **Claim**, run this function."

Send **request 2** in `test.http` (the good claim). Look at the `cds watch` terminal:

```
>>> New claim arriving: Hyderabad client visit
```

We never called this function. CAP did, at the right moment.

> Look at the response in `test.http`: `"claimNo": null`. Nobody gives the claim a number yet.

## 4.3 Act: give each new claim a number

Now the full file **`srv/claim-service.js`**:

```js
import cds from '@sap/cds'

let lastNumber = 6   // the last claim in our sample data is CLM-2026-006

export default class ClaimService extends cds.ApplicationService {
  init() {

    this.before('CREATE', 'Claims', (req) => {
      console.log('>>> New claim arriving:', req.data.title)
      lastNumber = lastNumber + 1
      const year = new Date().getFullYear()
      req.data.claimNo = `CLM-${year}-${String(lastNumber).padStart(3, '0')}`
    })

    return super.init()
  }
}
```

New pieces:
- `let lastNumber = 6`: a counter, outside the class, so it keeps its value between requests.
- `new Date().getFullYear()`: today's year, such as `2026`.
- `req.data.claimNo = ...`: we **change** the data before CAP saves it. This is what annotations can't do.
- The template string is the same one from Topic 2.

## 4.4 Prove it

Send request 2 twice. The responses show:

```json
"claimNo": "CLM-2026-007"
```

```json
"claimNo": "CLM-2026-008"
```

Open the Fiori preview of Claims: the new claims have numbers.

## 4.5 The weakness

Our counter lives in the server's **memory**.

| What happens | Result |
| --- | --- |
| The server restarts (an update, a crash, a deploy) | `lastNumber` goes back to 6 |
| With a real database, the old claims are still there | The next claim gets CLM-2026-007 **again**: a duplicate |

> In our class setup the database is also in memory, so a restart wipes the claims too and you won't see the duplicate. In a real system you would.

The fix: don't trust memory, **ask the database** for the last number. That needs `async`/`await` and `SELECT`, which come in Topic 7.

---

**Common mistakes**
- **The handler never runs, no error:** the file name doesn't match the `.cds` file, or it's not in `srv/`. Check for the `impl:` line.
- **Forgetting `return super.init()`:** the service doesn't work properly.
- **`'claims'` in lowercase:** entity names are case-sensitive. It must be `'Claims'`.
- **`require` instead of `import`:** "require is not defined" (Topic 3).
- **Putting `let lastNumber` inside the handler:** it starts at 6 every time, and every claim gets 007.
- **Using `after` instead of `before`:** the data is already saved, so changing `req.data` does nothing.

---

[← Topic 3: Node.js, npm and `package.json`](03-node-npm-package-json.md) · [All topics](README.md) · [Next: Topic 5: `before`, `on`, `after` and the `req` object →](05-before-on-after-req.md)
