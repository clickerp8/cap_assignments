# Class 7, Topic 11: Where real login comes from

[← Topic 10: i18n, the same app in Hindi, Telugu and German](10-i18n.md) · [All topics](README.md) · Next: [Topic 12: Homework, three requests from the company](12-homework.md) →

**New terms**
- **Production:** the real system that real people use, not our laptop.
- **Login service (identity service):** a separate system that knows all users and checks their passwords.
- **Token:** a small signed text that says who you are. Like a visitor badge: you get it once at the entrance and then show it at every door.
- **JWT (JSON Web Token):** the usual format of such a token.
- **Single sign-on:** log in once, and use many apps.
- **Profile:** settings in `package.json` that count only in one situation, for example `[development]`.

---

## 11.1 The story

The boss has seen the HR app and wants it live on Monday. Asha is proud. Then somebody asks: "Where are the passwords?"

In `package.json`. Everybody who gets the code can read them. And they are all `welcome`.

## 11.2 Our app should never know a password

Think of a visitor in a big company:

```
   1. Reception checks your ID card          →  the login service checks the password
   2. You get a badge with your name         →  you get a token
   3. Every door looks only at the badge     →  our app looks only at the token
```

The doors never see your ID card. They trust the badge, because only the reception can print one.

In the app:

```
  Ravi ──► login page ──► login service ──► token
                                              │
  Ravi ──► request + token ──► CAP checks the signature ──► req.user ──► our rules
```

1. Ravi opens the app and is sent to the company's login page.
2. The login service checks his password and gives him a **token**.
3. From then on, the token goes with every request. CAP checks that it's real, and fills `req.user`.

The token is **signed**. If somebody changes "ravi" into "asha" in it, the signature no longer fits, and CAP refuses it.

## 11.3 What changes in our code? Almost nothing

| Part | On the laptop | In production |
| --- | --- | --- |
| Who knows the users? | `package.json` | the login service |
| Who gives the roles? | we do, in `package.json` | an administrator |
| What comes with each request? | name and password | a token |
| `@requires`, `@restrict`, `where`, `$user` | our rules | **the same rules** |
| `req.user` in our handlers | our code | **the same code** |

All the work from Topics 3 to 9 stays. CAP keeps "who are you?" and "what may you do?" apart, so we can exchange the first one without touching the second.

**The two login services on SAP BTP**
- **IAS (Identity Authentication Service):** SAP's documentation says to **start new projects with it**.
- **XSUAA:** the older service. You will still meet it in many existing projects.

Section 11.6 compares them.

## 11.4 Demo 1: our roles, ready for the cloud

Somebody has to tell the cloud which roles exist. We don't write that by hand. Run this in the project folder:

```bash
cds compile srv --to xsuaa
```

CAP reads all our rules and prints the three roles (shortened):

```json
{
  "scopes": [
    { "name": "$XSAPPNAME.Employee" },
    { "name": "$XSAPPNAME.HR" },
    { "name": "$XSAPPNAME.Manager" }
  ],
  "role-templates": [
    { "name": "Employee" }, { "name": "HR" }, { "name": "Manager" }
  ]
}
```

An administrator later gives these roles to real people. A **scope** is XSUAA's word for a single permission.

## 11.5 Demo 2: the dangerous one

Let's pretend that our laptop is the real system. Stop `cds watch` and start the app in production mode:

```bash
cds serve all --in-memory --production
```

Send request 29 (Asha reads all salaries, password `welcome`): **`200`**. All the salaries!

Our test users work in production too, because we never said that they are only for testing.

**The fix:** put the `auth` block into the profile `[development]` in `package.json`:

```json
  "cds": {
    "requires": {
      "[development]": {
        "auth": {
          "kind": "basic",
          "users": { ... our 7 people, as before ... }
        }
      }
    }
  }
```

Now compare:

| Start with | Result |
| --- | --- |
| `cds watch` | everything works as before |
| `cds serve all --in-memory --production` | the app **doesn't start**: *Cannot find '@sap/xssec'* |

That error is good news. In production, CAP now expects real tokens. The package that checks them, `@sap/xssec`, isn't installed yet, and there's no login service either. **An app that doesn't start is better than an app that is open to everybody.**

Ask CAP which login it would use:

```bash
cds env get requires.auth.kind
cds env get requires.auth.kind --production
```

The first says `basic`, the second says `jwt`.

## 11.6 XSUAA or IAS + AMS?

Both ways check the login and give the app a signed token. The difference is **where the roles come from**.

| | XSUAA | IAS + AMS |
| --- | --- | --- |
| Use it for | existing projects | **new projects** |
| The token says | who you are **and** your roles | only who you are |
| Command | `cds add xsuaa` | `cds add ams` (adds IAS too), `npm install`, then `cds build --for ams` |
| File with the roles | `xs-security.json` | `ams/dcl/cap/basePolicies.dcl` |
| An administrator gives a person | a **role collection** (a group of roles) | a **policy** (a named package of rights) |

**AMS (Authorization Management Service)** is the partner of IAS: IAS knows who you are, AMS knows what you may do.

CAP fills both files from our `@requires` and `@restrict` rules. This is the one for AMS:

```
POLICY "Employee" {
    ASSIGN ROLE "Employee";
}
POLICY "HR" {
    ASSIGN ROLE "HR";
}
POLICY "Manager" {
    ASSIGN ROLE "Manager";
}
```

> **With the visitor badge:** the XSUAA badge shows your name and your roles. The IAS badge shows only your name, and the app checks a list (AMS) to see which roles you have.

With both, `req.user.is('HR')` and all our rules stay the same. **We don't run these commands today.** They belong to the class about deployment.

## 11.7 The whole class on one page

| Question | Tool | Topic |
| --- | --- | --- |
| Who are you? | login, `req.user` | 2, 11 |
| May you come in? | `@requires` | 3 |
| What may you do? | `@restrict`: `grant`, `to` | 4 |
| Which rows? | `where`, `$user` | 5, 6 |
| Is there a side door? | `excluding` | 7 |
| What can't a rule say? | code with `req.user` | 8 |
| What should the screen offer? | calculated yes/no fields | 9 |
| In which language? | `_i18n` files | 10 |

## 11.8 Files at the end of this topic

Only one file changed.

**`package.json`**
```json
{
  "name": "hr-app",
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
  "private": true,
  "cds": {
    "requires": {
      "[development]": {
        "auth": {
          "kind": "basic",
          "users": {
            "asha":   { "password": "welcome", "roles": ["Employee", "HR"] },
            "vikram": { "password": "welcome", "roles": ["Employee", "Manager"] },
            "latha":  { "password": "welcome", "roles": ["Employee", "Manager"] },
            "ravi":   { "password": "welcome", "roles": ["Employee"] },
            "sneha":  { "password": "welcome", "roles": ["Employee"] },
            "imran":  { "password": "welcome", "roles": ["Employee"] },
            "joseph": { "password": "welcome", "roles": ["Employee"] }
          }
        }
      }
    }
  }
}
```

---

**What to remember**
1. Our app never stores real passwords. A login service checks them.
2. The app gets a signed token, and CAP turns it into `req.user`.
3. Our rules stay the same on the laptop and in the cloud.
4. Test users belong under `[development]`.

**Common mistakes**
- **"I'll remove the test users later."** Nobody remembers. Put them under `[development]` on the first day.
- **Writing your own login page with a password table.** It looks easy, and it's one of the most dangerous things to build yourself.
- **Real passwords or keys in Git.** Once they're pushed, they stay in the history, even if you delete the line later.
- **Thinking the login service makes the app safe.** It answers only "who are you?". Without our rules, every logged-in employee could still read all the salaries.

---

[← Topic 10: i18n, the same app in Hindi, Telugu and German](10-i18n.md) · [All topics](README.md) · Next: [Topic 12: Homework, three requests from the company](12-homework.md) →
