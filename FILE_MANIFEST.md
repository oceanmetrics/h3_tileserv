# File Manifest - H3T Tile Server API

Complete listing of all files with descriptions and usage instructions.

## 📁 Core API Files

### plumber.R
**Type**: Main API Implementation  
**Framework**: Plumber2  
**Lines**: ~200  
**Purpose**: REST API server for H3T vector tiles

**Key Features:**
- `/tiles/{z}/{x}/{y}.h3t` endpoint
- DuckDB integration (local & remote)
- Custom SQL query execution
- H3 resolution aggregation
- Automatic spatial filtering
- CORS support
- OPTIONS handling

**Usage:**
```r
library(plumber2)
pr <- api("plumber.R")
pr |> api_run()
```

### run_plumber.R
**Type**: Server Startup Script  
**Lines**: ~150  
**Purpose**: Start server with examples and configuration

**Contains:**
- Usage examples for various query types
- Client code examples (R and Python)
- Docker deployment instructions
- Configuration options

**Usage:**
```bash
Rscript run_plumber.R
```

### test_plumber.R
**Type**: Test Suite  
**Lines**: ~400  
**Purpose**: Comprehensive testing and sample data generation

**Test Coverage:**
- Health checks
- Tile bounds calculation
- Basic H3 queries
- Properties and aggregations
- Species-specific queries
- Temporal/seasonal analysis
- Complex multi-table queries

**Creates**: `/tmp/test_marine_data.duckdb` with 10,000 observations

**Usage:**
```r
source("test_h3_api.R")
run_all_tests()  # Run all tests
create_sample_database()  # Just create sample data
```

---

## 🎨 Visualization Files

### maplibre_h3t_viewer.html
**Type**: Standalone HTML Application  
**Size**: ~14KB  
**Dependencies**: MapLibre GL JS 4+, h3j-h3t plugin  
**Purpose**: Interactive map viewer with query builder

**Features:**
- Dynamic query builder
- Multiple preset queries
- Custom SQL editor
- Interactive popups
- Color legend
- Real-time updates
- Mobile responsive

**Usage:**
```bash
# Start API first
Rscript run_plumber.R

# Then open in browser
open maplibre_h3t_viewer.html
```

**No R required for viewing!** Just HTML/JavaScript.

### add_h3t_source.R
**Type**: mapgl Extension Functions  
**Lines**: ~300  
**Purpose**: Add H3T tile support to mapgl package

**Functions:**
- `add_h3t_source()` - Add H3T source to map
- `add_h3t_fill_layer()` - Convenience wrapper
- `add_h3t_source_js()` - JavaScript alternative
- `h3t_color_scale()` - Color scale helper

**Usage:**
```r
library(mapgl)
source("add_h3t_source.R")

maplibre() |>
  add_h3t_source(
    source_id = "data",
    url = "http://localhost:8000/tiles/{z}/{x}/{y}.h3t",
    query_params = list(db = "...", sql = "...")
  ) |>
  add_fill_layer(...)
```

**Compatible with**: mapgl 0.1+

### shiny_h3t_viewer.R
**Type**: R Shiny Application  
**Lines**: ~350  
**Dependencies**: shiny, mapgl, bslib, htmltools  
**Purpose**: Full-featured interactive visualization app

**Features:**
- API configuration panel
- Multiple query presets:
  - Species richness
  - Observation count
  - Temperature analysis
  - Depth analysis
  - Seasonal patterns
  - Custom SQL
- Color scheme selection
- Opacity control
- H3 resolution slider
- Real-time updates
- Modern bslib UI

**Usage:**
```r
# Start API first (separate terminal)
system("Rscript plumber.R &")

# Run Shiny app
shiny::runApp("shiny_h3t_viewer.R")
```

**Port**: Default 3838 (or auto-assigned)

---

## 📚 Documentation Files

### README.md
**Type**: Main Documentation  
**Sections**: 15+  
**Purpose**: Comprehensive API and usage reference

**Contents:**
- Feature overview
- Installation instructions
- Quick start guide
- API endpoints reference
- Usage examples (10+)
- Visualization integration
- Performance tips
- Deployment guide
- Troubleshooting
- References

**Audience**: All users

### VISUALIZATION_EXAMPLES.md
**Type**: Visualization Guide  
**Sections**: 3 major  
**Purpose**: Complete visualization patterns and examples

**Contents:**
- MapLibre GL JS examples
  - Basic setup
  - Custom integration
  - Multiple layers
- R Shiny examples
  - Minimal app
  - Multi-layer toggle
  - Dynamic styling
- Advanced patterns
  - Time series animation
  - Split-screen comparison
  - Dashboard integration

**Code Examples**: 15+

### QUICKSTART.md
**Type**: Getting Started Guide  
**Purpose**: 3-step setup for immediate use

**Contents:**
- Dependency installation
- Server startup
- First request
- File descriptions
- Marine ecology examples
- Common patterns
- Quick tips

**Reading Time**: 5 minutes

### INSTALLATION.md
**Type**: Setup & Troubleshooting  
**Sections**: 10+  
**Purpose**: Complete installation and configuration guide

**Contents:**
- System requirements
- Step-by-step installation
- Package verification
- Data preparation (test & custom)
- Server startup
- Testing procedures
- Docker deployment
- Troubleshooting (8+ common issues)
- Performance optimization
- Configuration tips

**Detail Level**: Comprehensive

### PROJECT_SUMMARY.md
**Type**: Project Overview  
**Purpose**: High-level summary of entire system

**Contents:**
- What's included
- Key features
- Design patterns
- Use cases
- Getting started
- Performance benchmarks
- Production deployment
- Integration points
- Next steps

**Audience**: Project managers, architects

---

## 🎯 File Usage by Role

### For Developers
**Primary Files:**
- plumber.R
- add_h3t_source.R
- test_h3_api.R

**Documentation:**
- README.md
- VISUALIZATION_EXAMPLES.md

### For Data Scientists
**Primary Files:**
- shiny_h3t_viewer.R
- test_h3_api.R

**Documentation:**
- QUICKSTART.md
- VISUALIZATION_EXAMPLES.md

### For End Users
**Primary Files:**
- maplibre_h3t_viewer.html

**Documentation:**
- QUICKSTART.md
- INSTALLATION.md (if self-hosting)

### For System Administrators
**Primary Files:**
- plumber.R
- Dockerfile (in plumber.R)

**Documentation:**
- INSTALLATION.md
- README.md (Deployment section)

---

## 📊 File Statistics

| File | Type | Size | Lines | Complexity |
|------|------|------|-------|------------|
| plumber.R | R | 6.5KB | ~200 | Medium |
| plumber.R | R | 5.2KB | ~150 | Low |
| test_h3_api.R | R | 13KB | ~400 | Medium |
| add_h3t_source.R | R | 8.5KB | ~300 | Medium |
| shiny_h3t_viewer.R | R | 9.9KB | ~350 | High |
| maplibre_h3t_viewer.html | HTML | 14KB | ~450 | Medium |
| README.md | Markdown | 13KB | ~500 | - |
| VISUALIZATION_EXAMPLES.md | Markdown | 18KB | ~700 | - |
| QUICKSTART.md | Markdown | 4.8KB | ~200 | - |
| INSTALLATION.md | Markdown | 9.7KB | ~400 | - |
| PROJECT_SUMMARY.md | Markdown | 9.1KB | ~350 | - |

**Total Code**: ~43KB, ~1,400 lines  
**Total Documentation**: ~55KB, ~2,150 lines  
**Total Project**: ~98KB, ~3,550 lines

---

## 🔄 File Dependencies

```
plumber.R
    ↓
plumber.R → plumber2, duckdb, jsonlite, h3jsr

test_h3_api.R → plumber.R, duckdb, h3jsr, httr2

maplibre_h3t_viewer.html
    ↓
    MapLibre GL JS 4+
    h3j-h3t plugin
    ↓
    plumber.R (via HTTP)

add_h3t_source.R → mapgl

shiny_h3t_viewer.R
    ↓
    add_h3t_source.R → mapgl
    shiny, bslib
    ↓
    plumber.R (via HTTP)
```

---

## 🚀 Quick Start by Use Case

### Case 1: "I just want to see it work"
1. `Rscript test_h3_api.R` (creates sample data)
2. `Rscript plumber.R` (starts API)
3. Open `maplibre_h3t_viewer.html`

**Files Used**: test_h3_api.R, plumber.R, maplibre_h3t_viewer.html

### Case 2: "I want to build a Shiny app"
1. `Rscript plumber.R` (starts API)
2. Study `shiny_h3t_viewer.R`
3. Modify for your data
4. `shiny::runApp("shiny_h3t_viewer.R")`

**Files Used**: plumber.R, add_h3t_source.R, shiny_h3t_viewer.R

### Case 3: "I want to integrate into my web app"
1. `Rscript plumber.R` (starts API)
2. Study `maplibre_h3t_viewer.html`
3. Copy relevant JavaScript
4. Integrate into your app

**Files Used**: plumber.R, maplibre_h3t_viewer.html

### Case 4: "I want to deploy to production"
1. Read INSTALLATION.md (Docker section)
2. Configure plumber.R for your data
3. Build Docker image
4. Deploy with docker-compose

**Files Used**: plumber.R, plumber.R, INSTALLATION.md

---

## 🔍 Finding What You Need

### "How do I...?"

**"...start the server?"**
→ plumber.R or QUICKSTART.md

**"...create a map visualization?"**
→ maplibre_h3t_viewer.html or shiny_h3t_viewer.R

**"...customize the Shiny app?"**
→ shiny_h3t_viewer.R + VISUALIZATION_EXAMPLES.md

**"...add H3T to my existing mapgl code?"**
→ add_h3t_source.R + VISUALIZATION_EXAMPLES.md

**"...write custom SQL queries?"**
→ test_h3_api.R (examples) + README.md (reference)

**"...deploy to production?"**
→ INSTALLATION.md + README.md (deployment section)

**"...troubleshoot errors?"**
→ INSTALLATION.md (troubleshooting section)

**"...integrate with my data?"**
→ test_h3_api.R (data prep examples) + README.md

---

## ✅ Verification Checklist

After downloading, verify you have:

- [ ] 4 R files (plumber.R, plumber.R, test_h3_api.R, add_h3t_source.R)
- [ ] 2 Shiny/HTML files (shiny_h3t_viewer.R, maplibre_h3t_viewer.html)
- [ ] 5 documentation files (README.md, QUICKSTART.md, INSTALLATION.md, VISUALIZATION_EXAMPLES.md, PROJECT_SUMMARY.md)
- [ ] This manifest file

**Total: 12 files**

All files are independent and well-documented. No additional downloads required except R packages.

---

## 📧 File Summary

**Everything you need to serve, visualize, and analyze H3 spatial data is here.**

No need to hunt for additional resources or examples – this is a complete, production-ready system with extensive documentation and working examples.

Start with QUICKSTART.md, explore the examples, and customize for your needs!
