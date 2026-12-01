# Architecture graphics

Eight diagrams are provided in editable SVG and 1600 × 900 PNG. Matte black and white styling with neutral labels. The diagrams are newly authored illustrations of the actual implementation, not screenshots or original AWS evidence.

Official AWS icon download was attempted but unavailable in the packaging environment. No imitation AWS marks or unofficial icons are embedded. Download the official package from https://aws.amazon.com/architecture/icons/ and use the included renderer to embed the original service SVGs without changing their colors:

```bash
python3 -m pip install cairosvg
python3 07-architecture/render-diagrams.py --aws-icons-zip /path/to/official-aws-icon-package.zip
```

The optional icon path has not been executed because the package could not be retrieved. The default monochrome diagram render was executed. Third-party product names are labels only; no unverified brand logos are included. Follow AWS and vendor asset usage requirements.
