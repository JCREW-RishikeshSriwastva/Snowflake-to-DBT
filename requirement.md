# Task: Create DBT Model Design Documentation from Stored Procedures

## Objective

I have multiple existing SQL stored procedures that I want to migrate to DBT.

Use the provided **“Vendor Dimension - DBT Model Design”** document as the reference template. Analyze my stored procedure SQL files and create similar, concise Markdown design documents for the tables and models involved in the migration.

Do not create an overly detailed migration specification. Follow the structure, writing style, and level of detail of the vendor dimension example.

## 1. Documentation Folder Structure

Create the following structure:

dbt-model-documentation/
├── README.md
├── stored-procedure-inventory.md
├── dependency-matrix.md
└── models/
    ├── dim_customer.md
    ├── dim_vendor.md
    ├── fact_sales.md
    └── other_model_designs.md

The model names above are examples only. Use the actual tables and proposed DBT models identified from my stored procedures.

### README.md — Master Navigation

Create a master Markdown file containing:

- Project overview
- List of all documented DBT models
- Links to individual model design documents
- Grouping by business domain, dimension, fact, or other relevant category
- High-level model dependency diagram
- Documentation completion status

Keep the README concise. Its primary purpose is navigation.

### stored-procedure-inventory.md

List all discovered stored procedures, their target tables, associated business areas, and corresponding model design documents.

### dependency-matrix.md

Show the relationships between stored procedures, source tables, target tables, and proposed DBT models. Highlight shared tables and dependencies where applicable.

### Individual Model Design Files

Create one Markdown file per logical target DBT model, using the vendor dimension example as the template.

Do not automatically create one model per stored procedure or one model per temporary table. Determine the logical target models from the SQL.

## 2. Required Structure for Each Model Design

Follow this structure from the vendor dimension reference:

### Overview
- Model purpose
- Business use case
- Granularity

### Model Architecture
Show the source tables, transformations, and final DBT model using a simple flow diagram.

### Dimension Model / Fact Model / Other Model
Use an appropriate heading based on the actual model type.

Include:
- Purpose
- Granularity
- Source tables and join logic
- Fields included, with source columns, transformation logic, data types where known, and descriptions
- Important transformations
- Data quality checks
- DBT configuration, including materialization and unique key where appropriate
- Model dependencies

### Special Considerations
Include only relevant items, such as:
- Duplicate handling
- Multiple addresses or contacts
- Null handling
- Historical data
- Incremental loading
- Shared dimensions
- Business rules requiring confirmation

### Future Enhancements
List a few relevant potential improvements, if applicable.

Follow the same concise documentation style as the provided vendor dimension example. Do not add unnecessary sections merely to make every document identical.

## 3. Analysis Rules

1. Analyze the supplied stored procedures to identify source tables, target tables, transformations, joins, and business rules.
2. Base the design on the actual SQL rather than inventing requirements.
3. Preserve actual table and column names from the source SQL.
4. Identify the expected grain and keys from the available logic; mark uncertain details as requiring confirmation.
5. Recommend appropriate DBT models and dependencies using `source()` and `ref()` conventions.
6. Document only relevant transformations rather than reproducing entire stored procedures.
7. Distinguish existing logic from proposed DBT improvements.
8. Identify shared tables or transformations used by multiple procedures.
9. Do not modify the original SQL files.
10. Do not create actual DBT SQL models unless explicitly requested. The deliverable is Markdown design documentation only.

## 4. Completion Requirements

- Create one master README with working relative links.
- Create a separate design document for every identified logical target model.
- Ensure all supplied stored procedures are represented in the inventory.
- Use the vendor dimension example as the consistent reference.
- Save the Markdown files in the specified folder.
- Report the number of procedures analyzed, models documented, and any unresolved questions.

Start by inventorying the stored procedures and identifying the logical target models. Then generate the individual design documents and master navigation file.