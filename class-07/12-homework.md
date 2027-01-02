# Class 7, Topic 12: Homework, three requests from the company

[← Topic 11: Where real login comes from](11-real-login.md) · [All topics](README.md)

Start from your project at the end of Topic 11. Write a request in `test.http` for every check, and test with **at least two different users** each time.

---

## Task 1: "Can I see my own salary?" (easy)

**The story.** Ravi asks Asha every month for his salary. She says: "Please look it up yourself, but only yours!"

**Your job:** add one rule, so that every employee can **read their own salary** and nobody else's.

**Done when**
- Ravi sees exactly 1 salary: 60,000.
- Vikram sees 1 salary too. He's a manager, but he doesn't see his team's salaries.
- Asha still sees all 7.
- Ravi opens `Salaries('S002')` (Vikram's): `404`.
- Ravi tries to change his own salary: `403`.

---

## Task 2: "The auditor is coming" (medium)

**The story.** Once a year an auditor checks the company. An **auditor** is a person from outside who checks that everything was done correctly. Her name is Meena. She isn't an employee. She must see a lot, and she must not change anything.

**Your job**
1. Add a mock user `meena` with the password `welcome` and **one** new role, `Auditor`.
2. She may **read** all salaries and all leave requests.
3. She may not change, approve or create anything.
4. Let `whoAmI()` show the new role too.

**Done when**
- Meena reads 7 salaries and 8 leave requests.
- Meena approves Imran's leave: `403`.
- Meena asks for leave: `403`.
- Meena changes a salary: `403`.
- `whoAmI()` gives `meena` and `["Auditor"]`.

---

## Task 3: "I typed the wrong date" (harder)

**The story.** Sneha's check-up takes one day longer. Today she has to withdraw her request and write a new one. She asks: "Why can't I just correct it?"

**Your job**
1. Employees may **change their own** leave request while it's still New.
2. Then stop and **think like Ravi**. He can now send any field of his own request. What could he do with that? Try it.
3. Close the hole you found.

**Done when**
- Sneha changes the end date of her check-up to 13 January: `200`.
- Sneha changes her rejected request (28 to 29 December): `403`.
- Ravi changes Sneha's request: `403`.
- Vikram changes Ravi's request: `403`. He may decide it, but not rewrite it.
- **No employee can make a request appear in somebody else's list.** Asha in HR still can.

> Hint: read Topic 8 again. Which fields should never come from the client?

---

## Questions to answer in writing (short)

1. What is the difference between `401` and `403`? Give one example for each from our app.
2. Ravi's Approve button is grey. Why do we still need the rule in the service?
3. Why is `Salaries?$expand=employee` safe, but `Employees?$expand=salary` was not?
4. Log in to the Fiori preview as Meena and select a New leave request. What do you notice about the Approve button? Is that a security problem?

---

## Post in the WhatsApp group

1. Ravi's `Salaries` with one row.
2. Meena's `403` when she tries to approve.
3. Your request from task 3 that attacked the app, and the answer **after** your fix.

---

[← Topic 11: Where real login comes from](11-real-login.md) · [All topics](README.md)
