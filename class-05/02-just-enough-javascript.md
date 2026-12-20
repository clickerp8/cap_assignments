# Class 5, Topic 2: Just enough JavaScript

[← Topic 1: The pain, and what annotations can fix](01-the-pain-and-assert.md) · [All topics](README.md) · [Next: Topic 3: Node.js, npm and `package.json` →](03-node-npm-package-json.md)


We learn only the 6 things our event handlers will use, all with claim data.

**New terms**
- **JavaScript:** the programming language CAP uses for its Node.js code.
- **Node.js:** the program that runs JavaScript on your laptop or a server, outside the browser.
- **Online compiler:** a website where you type JavaScript, click Run, and see the result. Nothing to install.
- **Variable:** a name that holds a value.
- **Object:** a group of named values, like one row of a table.
- **Array:** a list of values, like a whole table.
- **Arrow function:** a short way to write a function: `(x) => ...`.

---

## 2.1 Open the online compiler

Open **https://www.programiz.com/javascript/online-compiler/** in your browser. No sign-in needed.

- Delete the sample code on the left.
- Type the code from each step **below the code you already have**, then click **Run**.
- The result appears on the right. Only what you print with `console.log(...)` is shown.

> In this topic we add to one program step by step. Don't delete earlier steps.

## 2.2 Variables: `const` and `let`

```js
// 2.2 Variables
const limit = 2000
let total = 0
total = total + 1200
console.log('Total:', total)
```

Result: `Total: 1200`

- `const`: the value never changes. Use it by default.
- `let`: the value can change, like a running total.
- `console.log(...)` prints a value. It's our main tool to see what code is doing.

**Try it:** add `limit = 3000` at the end and click Run.
Result: `TypeError: Assignment to constant variable.` JavaScript protects a `const`. **Delete that line** before you go on, or the program stops there.

## 2.3 Objects, and the two jobs of `{ }`

```js
// 2.3 Objects
const item = { category: 'MEALS', amount: 3500 }
console.log(item.amount)
console.log(item.category)
```

Results: `3500`, then `MEALS`

> This is exactly what `req.data` looks like inside an event handler: the data the user sent.

**Hands-on: `{ }` has two jobs in JavaScript.** Add this and Run:

```js
// 2.3b Two jobs of { }
const claim = { title: 'Client visit', total: 27050 }   // job 1: an object (data)
if (claim.total > 25000) {                               // job 2: a block (code)
  console.log('Big claim:', claim.title)
}
console.log(claim)
```

Results: `Big claim: Client visit`, then `{ title: 'Client visit', total: 27050 }`

| Where `{ }` appears | Job | Inside you find |
| --- | --- | --- |
| After `=` or inside `( )` | **Object**: holds data | `name: value` pairs, separated by commas |
| After `if (...)`, `for (...)`, `function ...()`, `=>` | **Block**: holds code | lines of code |

**Your turn (1 min):** make an object `employee` with `name: 'Priya Sharma'` and `department: 'Sales'`, and print `employee.name`.

## 2.4 `if`, `==` and `===`

```js
// 2.4 if and ===
if (item.amount > limit) {
  console.log('Over the limit!')
}
console.log(item.category === 'MEALS')
```

Results: `Over the limit!`, then `true`

- `>` `<` `>=` `<=` compare numbers.
- `=` (one sign) **puts** a value in a variable. It does not compare.
- `==` (two signs) compares, but first **converts** both sides to the same type. So the number `2000` and the text `'2000'` count as equal.
- `===` (three signs) compares the value **and** the type. Number `2000` and text `'2000'` are not equal.

**Hands-on: see the difference.** Add this and Run:

```js
// 2.4b == vs ===
console.log(2000 == '2000')
console.log(2000 === '2000')
console.log(0 == '')
console.log(0 === '')
```

Results: `true`, `false`, `true`, `false`

> `0 == ''` is `true`: an empty text "equals" zero. That's how bugs sneak in. **Always use `===`.**

## 2.5 Template strings: quotes vs backticks

```js
// 2.5 Template strings
const year = 2026
console.log(`CLM-${year}-${String(7).padStart(3, '0')}`)
```

Result: `CLM-2026-007`

- Backticks `` ` `` (the key left of `1`) let you put values inside `${ }`.
- `padStart(3, '0')` adds zeros in front until there are 3 characters: `7` becomes `007`.

> We'll use this in Topic 4 to number new claims.

**Hands-on: the same message three ways.** Add this and Run:

```js
// 2.5b Quotes vs backticks
const name = 'Priya'
const amount = 1850
console.log('Hello ' + name + ', your dinner was ' + amount + ' INR')
console.log(`Hello ${name}, your dinner was ${amount} INR`)
console.log('Hello ${name}')
console.log(`Total with tax: ${amount * 1.18} INR`)
```

Results:

```
Hello Priya, your dinner was 1850 INR
Hello Priya, your dinner was 1850 INR
Hello ${name}
Total with tax: 2183 INR
```

- Line 1: the old way, gluing pieces with `+`. Works, but easy to forget a space.
- Line 2: backticks. Same result, easier to read.
- Line 3: normal quotes print `${name}` **as text**. `${ }` only works inside backticks.
- Line 4: you can put a calculation inside `${ }`.

**Your turn (1 min):** print `Claim CLM-2026-005 has 3 items` using backticks, with the number 3 in a variable.

## 2.6 Functions: from normal to arrow

A **function** is a small machine: data goes in, an answer comes out. We write the same function three ways.

```js
// 2.6 Functions
// Way 1: normal function
function isOverNormal(item) {
  return item.amount > 2000
}
console.log(isOverNormal({ amount: 3500 }))

// Way 2: arrow function, with a block
const isOverArrow = (item) => {
  return item.amount > 2000
}
console.log(isOverArrow({ amount: 3500 }))

// Way 3: short arrow function, one line
const isOver = (item) => item.amount > 2000
console.log(isOver({ amount: 3500 }))
console.log(isOver({ amount: 650 }))
```

Results: `true`, `true`, `true`, `false`

How we got from Way 1 to Way 3:
1. Remove the word `function`, put the function in a `const`, and add `=>` after `(item)`.
2. If the block has only one `return` line, remove `{ }` and `return`. The answer is returned by itself.

> An event handler is usually written as an arrow function, which we give to CAP. CAP calls it at the right moment.

**Full result of the whole program** after 2.6 (without the "your turn" lines):

```
Total: 1200
3500
MEALS
Big claim: Client visit
{ title: 'Client visit', total: 27050 }
Over the limit!
true
true
false
true
false
CLM-2026-007
Hello Priya, your dinner was 1850 INR
Hello Priya, your dinner was 1850 INR
Hello ${name}
Total with tax: 2183 INR
true
true
true
false
```

## 2.7 Arrays and loops, in Node.js

Our CAP code runs in **Node.js** on our laptop, not in a website. So the last step runs there. In VS Code, open a **second** terminal (keep `cds watch` running in the first). Create **`playground.js`** in the project root:

```js
// playground.js: practice JavaScript with Priya's claim
const year = 2026
const lastNumber = 6

const items = [
  { category: 'FLIGHT', amount: 11200 },
  { category: 'HOTEL',  amount: 14000 },
  { category: 'MEALS',  amount: 1850 }
]

// 1. Total of all items
let total = 0
for (const item of items) {
  total += item.amount
}
console.log('Total:', total)

// 2. Next claim number
const nextNo = `CLM-${year}-${String(lastNumber + 1).padStart(3, '0')}`
console.log('Next claim number:', nextNo)

// 3. Which items are over 2,000?
const isOver = (item) => item.amount > 2000
for (const item of items) {
  if (isOver(item)) {
    console.log(item.category, 'is over 2000')
  }
}
```

Run it:

```bash
node playground.js
```

Result:

```
Total: 27050
Next claim number: CLM-2026-007
FLIGHT is over 2000
HOTEL is over 2000
```

- `[ ... ]` is an array: a list of objects.
- `for (const item of items)` goes through the list one item at a time.
- `total += item.amount` is short for `total = total + item.amount`.
- `console.log(...)` prints to the terminal. It's our main tool to see what code is doing.

> 27,050 is the total of claim CLM-2026-005 in our sample data. Check it in the browser.

## 2.8 For SAP pros: ABAP to JavaScript

| ABAP | JavaScript |
| --- | --- |
| `DATA lv_total TYPE p` | `let total = 0` |
| `CONSTANTS` | `const` |
| structure | object `{ }` |
| internal table | array `[ ]` |
| `LOOP AT lt_items INTO ls_item` | `for (const item of items)` |
| `CONCATENATE` or `|CLM-{ year }|` | `` `CLM-${year}` `` |
| `WRITE` | `console.log()` |

## 2.9 Try it yourself (5 min)

Change `playground.js` so that it:
1. Uses Rahul's claim CLM-2026-002: TAXI 1800 and MEALS 650. The total should be 2450.
2. Prints "MEALS is over its limit" only for Meals items over 2,000.

---

**Common mistakes**
- **`=` instead of `===`** in an `if`: it assigns instead of comparing.
- **`==` instead of `===`:** `0 == ''` is `true`. Use three signs.
- **Short arrow with `{ }` but no `return`:** `(item) => { item.amount > 2000 }` gives `undefined`. With `{ }` you must write `return`.
- **Mixing up the two jobs of `{ }`:** an object needs `name: value` and commas; a block needs lines of code.
- **Changing a `const`:** "Assignment to constant variable". Use `let` for values that change.
- **Normal quotes instead of backticks:** `'CLM-${year}'` prints `CLM-${year}` literally.
- **Numbers stored as text:** `"1200" + 650` gives `"1200650"`, not 1850. Our app shows Decimals as text like `"1200.00"`. Use `Number(...)` to be safe: `Number("1200.00") + 650` gives `1850`.
- **Online compiler shows nothing:** you forgot `console.log(...)`. A value on its own line is not printed.
- **The program stops after the `const` test:** delete the line `limit = 3000`.
- **`node playground.js` gives "Cannot find module":** you're in the wrong folder. Run it inside `expense-claims`.

---

[← Topic 1: The pain, and what annotations can fix](01-the-pain-and-assert.md) · [All topics](README.md) · [Next: Topic 3: Node.js, npm and `package.json` →](03-node-npm-package-json.md)
