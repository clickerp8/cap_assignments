# Fiori class, Part 2 of 7: Generate the Fiori app

# Part B: Generate the Fiori app

## Step 7: Run the SAP Fiori application generator

**Goal:** a working List Report and Object Page app for Tickets, made in a few clicks.

### The concept

- **SAP Fiori** is SAP's design for business screens. Every S/4HANA app you have seen uses it.
- **Fiori elements** is a set of ready-made Fiori screens. You don't write the screen. You give it a service and annotations, and it draws a standard screen.
- A **List Report** is a page with filters and a table. An **Object Page** shows one record. Together they are called **List Report and Object Page**, or LROP.
- The **application generator** creates the app files once. After that, we change the screen with annotations, not with code.

### Do it

Stop `cds watch` (Ctrl+C). Press **Ctrl+Shift+P** (Cmd+Shift+P on Mac), type **Fiori: Open Application Generator**, press Enter. A wizard opens in a VS Code tab. Fill in its four screens (labels from generator version 1.34.0):

1. **Template Selection:** **List Report Page**. **Next**.
2. **Data Source and Service Selection:**
   - **Data Source:** Use a Local CAP Project
   - **Choose your CAP project:** helpdesk. If it isn't listed, choose "Manually select CAP project folder path" and pick the `helpdesk` folder
   - **OData service:** TicketService (Node.js)
   - **Next**
3. **Entity Selection:**
   - **Main Entity:** Tickets
   - **Navigation Entity:** None
   - **Automatically add table columns to the list page and a section to the object page if none already exists?** Yes. The wizard notes "Basic value helps will also be created."
   - **Table Type:** Responsive
   - **Next**
4. **Project Attributes:**
   - **Module Name:** `tickets`
   - **Application Title:** `Helpdesk Tickets`
   - **Application Namespace:** leave empty
   - **Description:** `Helpdesk tickets list and object page`
   - **Project Folder Path:** already the `helpdesk` folder. Leave it
   - **Minimum SAPUI5 Version:** leave the default
   - **Enable TypeScript**, **Add Deployment Configuration**, **Add SAP Fiori Launchpad Configuration:** No
   - **Use Virtual Endpoints for Local Preview:** leave the default
   - **Configure Advanced Options:** No
   - **Finish**

The generator writes the files and runs `npm install`. Wait until the terminal is quiet.

**Expected result:** a new folder `app/tickets`, and the message that the application has been generated.

## Step 8: What the generator created

**Goal:** know every generated file, and know which one we will change.

```text
helpdesk/
  app/
    services.cds               <- one line, links the app's annotations to CAP
    tickets/
      annotations.cds          <- the screen, described in CDS. We change this all day
      package.json, ui5.yaml   <- tools to run the app
      webapp/
        manifest.json          <- the app's settings: which service, which pages
        Component.js           <- starts the app
        index.html             <- the page you open, loads SAPUI5 from SAP's site
        i18n/i18n.properties   <- texts, like the app title
        test/...               <- generated tests, ignore today
  package.json                 <- changed by the generator
```

### File 1: `app/services.cds`

```cds
using from './tickets/annotations';
```

`cds watch` reads every `.cds` file in `db/`, `srv/` and `app/`. This line pulls in `tickets/annotations.cds`, so our annotations become part of the service.

### File 2: `app/tickets/annotations.cds`, as generated

```cds
using TicketService as service from '../../srv/ticket-service';
annotate service.Tickets with @(
    UI.FieldGroup #GeneratedGroup : {
        $Type : 'UI.FieldGroupType',
        Data : [
            {
                $Type : 'UI.DataField',
                Label : 'title',
                Value : title,
            },
            {
                $Type : 'UI.DataField',
                Label : 'description',
                Value : description,
            },
            {
                $Type : 'UI.DataField',
                Label : 'category_code',
                Value : category_code,
            },
            {
                $Type : 'UI.DataField',
                Label : 'priority',
                Value : priority,
            },
            {
                $Type : 'UI.DataField',
                Label : 'status',
                Value : status,
            },
            {
                $Type : 'UI.DataField',
                Label : 'assignedTo',
                Value : assignedTo,
            },
        ],
    },
    UI.Facets : [
        {
            $Type : 'UI.ReferenceFacet',
            ID : 'GeneratedFacet1',
            Label : 'General Information',
            Target : '@UI.FieldGroup#GeneratedGroup',
        },
    ],
    UI.LineItem : [
        {
            $Type : 'UI.DataField',
            Label : 'title',
            Value : title,
        },
        {
            $Type : 'UI.DataField',
            Label : 'description',
            Value : description,
        },
        {
            $Type : 'UI.DataField',
            Label : 'category_code',
            Value : category_code,
        },
        {
            $Type : 'UI.DataField',
            Label : 'priority',
            Value : priority,
        },
        {
            $Type : 'UI.DataField',
            Label : 'status',
            Value : status,
        },
    ],
);

annotate service.Tickets with {
    category @Common.ValueList : {
        $Type : 'Common.ValueListType',
        CollectionPath : 'Categories',
        Parameters : [
            {
                $Type : 'Common.ValueListParameterInOut',
                LocalDataProperty : category_code,
                ValueListProperty : 'code',
            },
            {
                $Type : 'Common.ValueListParameterDisplayOnly',
                ValueListProperty : 'name',
            },
        ],
    }
};
```

**What this code does**

| Part | Meaning |
| --- | --- |
| `using TicketService as service from '../../srv/ticket-service';` | Brings in our service and gives it a short name, `service`. `../../` goes up from `app/tickets` to the project folder |
| `annotate service.Tickets with @( ... );` | **Annotate** adds notes to an entity that already exists, without changing its file. Here: notes for the Tickets of TicketService |
| `UI.LineItem : [ ... ]` | The **columns of the list page**, in order. Each `{ Value : field }` is one column |
| `$Type : 'UI.DataField'` | "Show the value of a field". It's the default, so we can leave it out later |
| `Label : 'title'`, `Label : 'category_code'` | A column header. Our model has no labels yet, so the generator wrote the technical name of each field. A `Label` written here beats every other label. **In Part C we empty this file and write our own, and Concept 5 adds real labels** |
| `UI.FieldGroup #GeneratedGroup` | A **group of fields** shown as a form. `#GeneratedGroup` is its name, called a qualifier |
| `UI.Facets : [ ... ]` | The **sections of the object page**. One section, "General Information", which shows the field group |
| `Target : '@UI.FieldGroup#GeneratedGroup'` | Which annotation the section shows |
| `annotate service.Tickets with { category @Common.ValueList ... }` | Notes on one field. A **value help** for category: the list of choices comes from `Categories`. `InOut` writes the picked `code` into `category_code`. `DisplayOnly` shows the `name` beside it |

`@( ... )` after `with` annotates the **entity**. `{ field @... }` after `with` annotates **fields**.

### File 3: `app/tickets/webapp/manifest.json`, the parts that matter

```json
"dataSources": {
  "mainService": {
    "uri": "/odata/v4/ticket/",
    "type": "OData",
    "settings": { "odataVersion": "4.0" }
  }
}
```

```json
"routes": [
  { "pattern": ":?query:", "name": "TicketsList", "target": "TicketsList" },
  { "pattern": "Tickets({key}):?query:", "name": "TicketsObjectPage", "target": "TicketsObjectPage" }
],
"targets": {
  "TicketsList": {
    "name": "sap.fe.templates.ListReport",
    "options": { "settings": { "contextPath": "/Tickets" } }
  },
  "TicketsObjectPage": {
    "name": "sap.fe.templates.ObjectPage",
    "options": { "settings": { "contextPath": "/Tickets" } }
  }
}
```

(Shortened. The real file has a few more settings.)

| Part | Meaning |
| --- | --- |
| `"uri": "/odata/v4/ticket/"` | The app gets all its data from our service. It has no data of its own |
| `"odataVersion": "4.0"` | OData V4, the version CAP serves |
| `routes` | The two pages and their addresses: the list (empty address) and one ticket (`Tickets(...)`) |
| `sap.fe.templates.ListReport`, `sap.fe.templates.ObjectPage` | The Fiori elements templates that draw the pages |
| `"contextPath": "/Tickets"` | Both pages show the entity set `Tickets` |

### File 4: `app/tickets/webapp/i18n/i18n.properties`

```properties
appTitle=Helpdesk Tickets
appDescription=Helpdesk tickets list and object page
```

The title we typed in the wizard. **i18n** means internationalization: texts in a separate file, so they can be translated.

### File 5: the root `package.json`, after the generator

```json
{
  "name": "helpdesk",
  "version": "1.0.0",
  "type": "module",
  "dependencies": {
    "@sap/cds": "^10"
  },
  "devDependencies": {
    "@cap-js/sqlite": "^3",
    "cds-plugin-ui5": "^0.17.0"
  },
  "scripts": {
    "start": "cds-serve",
    "watch-tickets": "cds watch --open tickets/index.html?sap-ui-xx-viewCache=false --livereload false"
  },
  "private": true,
  "workspaces": [
    "app/*"
  ],
  "sapux": [
    "app/tickets"
  ]
}
```

| New line | Meaning |
| --- | --- |
| `"cds-plugin-ui5"` | A plugin that lets `cds watch` serve the Fiori app at `/tickets/` |
| `"watch-tickets"` | A shortcut: starts `cds watch` and opens the app in the browser |
| `"workspaces": [ "app/*" ]` | Every folder in `app` is its own small npm project, installed with the main one |
| `"sapux": [ "app/tickets" ]` | Tells SAP's tools where the Fiori app is |

## Step 9: Run the app

**Goal:** see the app in the browser.

```bash
npm run watch-tickets
```

This starts `cds watch` and opens `http://localhost:4004/tickets/index.html`. Plain `cds watch` works too: open `http://localhost:4004` and click `/tickets/index.html` under Web Applications.

**Expected result in the terminal:**

```text
[cds-plugin-ui5] Mounting /tickets to UI5 app .../helpdesk/app/tickets (id=tickets)
[cds] - loaded model from 6 file(s):
  app/services.cds
  app/tickets/annotations.cds
  srv/ticket-service.cds
  db/schema.cds
  node_modules/@sap/cds/common.cds
  db/common.cds
[cds] - serving TicketService { at: [ '/odata/v4/ticket' ] ... }
```

**Expected result in the browser:** an app titled **Helpdesk Tickets**, a filter bar, and a table. Press **Go** if the table is empty. 20 tickets, 5 columns, with the technical names as headers: title, description, category\_code, priority, status. Click a row: an object page with one section, General Information, with every field.

**Think:** you are a helpdesk agent. What is wrong with this screen?

Each one is a concept today:

- No filter for status or priority. The long description fills the table. (Concepts 2 and 3)
- The headers are technical names: **title**, **category\_code**, **priority**. (Concept 5)
- No colours: I can't see what's urgent. (Concept 6)
- The ticket page is one long form. No comments. (Concept 4)
- The category shows **HARDWARE**, not Hardware. (Concept 7)
- No button to create or edit a ticket. (Concept 8)

**Common errors**

| You see | Fix |
| --- | --- |
| "Fiori: Open Application Generator" is not in the list | Install SAP Fiori tools - Extension Pack, then **Developer: Reload Window** |
| The generator doesn't list the CAP project | Open the `helpdesk` folder itself in VS Code, not its parent. Or use "Manually select CAP project folder path" |
| "A module with this name already exists in the folder" | The app was generated before. Delete `app/tickets`, or use another module name |
| `app/services.cds` has the same `using` line twice | The generator ran twice. Keep one line |
| `/tickets/index.html` is missing on localhost:4004 | `npm install` didn't run in the project folder. Run it, then start `cds watch` again |
| Blank white page | No internet, or SAP's site is blocked. Press F12, open Console, look for `sap-ui-core.js` failing |
