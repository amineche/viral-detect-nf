# viral-detect-nf

A Nextflow (DSL2) pipeline for detecting viruses in NGS reads. Each step runs in its own Docker container.

The current version performs read quality control. Viral detection steps will be added next (see [Roadmap](#roadmap)).

## Current workflow

```
paired-end FASTQ ──> fastp (one task per sample) ──> MultiQC (one task, all samples)
```

| Step | Tool | Container |
|------|------|-----------|
| Read trimming and filtering | fastp 1.4.0 | `quay.io/biocontainers/fastp:1.4.0--h43da1c4_0` |
| Aggregated QC report | MultiQC 1.35 | `quay.io/biocontainers/multiqc:1.35--pyhdfd78af_2` |

### fastp settings

| Option | Value | Purpose |
|--------|-------|---------|
| `--detect_adapter_for_pe` | on | Adapter auto-detection for paired-end reads (off by default in PE mode) |
| `--qualified_quality_phred` | 17 | Minimum Phred score for a base to count as qualified |
| `--unqualified_percent_limit` | 15 | Discard reads with more than 15 % unqualified bases |
| `--n_base_limit` | 15 | Discard reads with more than 15 N bases |
| `--length_required` | 35 | Discard reads shorter than 35 bp after trimming |
| `--low_complexity_filter` | threshold 30 (fastp default) | Remove low-complexity reads, which can cause false-positive taxonomic hits |
| `--dont_eval_duplication` | on | Skip duplication analysis (faster; not needed for detection) |

These thresholds are loosely based on the CZ ID short-read mNGS pipeline ([chanzuckerberg/czid-workflows](https://github.com/chanzuckerberg/czid-workflows)). They have not been tuned on real data yet.

## Requirements

- Nextflow **26.10.7**. Some behaviour differs from 26.04: for example, closures such as `path { process.name }` in the `output {}` block fail in 26.10.7.
- Docker

## Usage

Quick test on the bundled test data (see [Test data](#test-data) to download it first):

```bash
nextflow run main.nf -profile local,test
```

On your own data:

```bash
nextflow run main.nf -profile local --reads 'my_data/*_R{1,2}.fastq.gz'
```

A profile is required. No container engine is enabled outside profiles, so a run without `-profile` fails with `fastp: command not found` (exit status 127). `--reads` is also required: without it (and without `-profile test`), the run stops with `Parameter 'reads' is required but no value was provided`.

| Profile | Use |
|---------|-----|
| `local` | Run on the current machine (laptop or a single EC2 instance) with Docker |
| `test` | Set `--reads` to the test data in `test_data/`. Combine it with an execution profile: `-profile local,test` |

| Option | Default | Description |
|--------|---------|-------------|
| `-profile` | | Execution profile(s), comma-separated (see above) |
| `--reads` | none (required) | Glob pattern for paired-end FASTQ files |
| `-o` | `results` | Output directory (Nextflow option, single dash) |
| `-resume` | | Reuse cached results from a previous run |

Example:

```bash
nextflow run main.nf -profile local --reads 'my_data/*_R{1,2}.fastq.gz' -o my_results -resume
```

Quote the glob pattern so that the shell does not expand it.

With the `local` profile, containers run with the host user ID (`docker.runOptions = '-u $(id -u):$(id -g)'`), so files in `work/` are owned by you, not by `root`.

## Outputs

```
results/
├── cleaned_fq/          # filtered reads: <sample>_filtered_R{1,2}.fastq.gz
└── reports/             # fastp reports: <sample>_qc_report.{html,json}
    └── multiqc/         # multiqc_report.html, multiqc_data/
```

Outputs are published with workflow outputs (`publish:` and `output {}`) in `copy` mode.

## Test data

The pipeline is tested on small Illumina paired-end amplicon datasets (`sample1`, `sample2`) from the nf-core/viralrecon test set, hosted in the [nf-core/test-datasets](https://github.com/nf-core/test-datasets/tree/viralrecon) repository (`viralrecon` branch, `illumina/amplicon`). The files are not stored in this repository. Please refer to nf-core/test-datasets for their licence terms.

Download them into `test_data/`, which the `test` profile reads from:

    mkdir -p test_data && cd test_data
    B=https://raw.githubusercontent.com/nf-core/test-datasets/viralrecon/illumina/amplicon
    wget $B/sample1_R1.fastq.gz $B/sample1_R2.fastq.gz \
         $B/sample2_R1.fastq.gz $B/sample2_R2.fastq.gz

These datasets are only meant to check that the workflow runs end to end. They are not suitable for evaluating detection performance.

## Roadmap

- [x] Read QC with fastp and MultiQC
- [ ] Host read removal
- [ ] Taxonomic classification with Kraken2
- [ ] Mapping to viral genomes with minimap2
- [ ] Custom Docker image for one step
- [ ] Execution on AWS (S3, AWS Batch), with recorded runtime and cost
