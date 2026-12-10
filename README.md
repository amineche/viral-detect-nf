# viral-detect-nf

A Nextflow (DSL2) pipeline for detecting viruses in NGS reads. Each step runs in its own Docker container.

The current version performs read quality control, host read removal and taxonomic screening with kraken2. Confirmation of candidate viruses by mapping will be added next (see [Roadmap](#roadmap)).

## Current workflow

```
paired-end FASTQ ──> fastp ──> bowtie2 + samtools: host read removal ──> host-free FASTQ ──> kraken2 ──> kraken2 reports
                                ▲                                                            ▲
host FASTA ──> bowtie2-build ───┤ (index reused)                     kraken2 database ───────┘ (shared by all samples)
or existing bowtie2 index ──────┘

fastp JSON reports + bowtie2 logs + kraken2 reports + tool versions ──> MultiQC (one task, all samples)
```

| Step | Tool | Container |
|------|------|-----------|
| Read trimming and filtering | fastp 1.4.0 | `quay.io/biocontainers/fastp:1.4.0--h43da1c4_0` |
| Aggregated QC report | MultiQC 1.35 | `quay.io/biocontainers/multiqc:1.35--pyhdfd78af_2` |
| Host index | bowtie2 2.5.5 | `community.wave.seqera.io/library/bowtie2:2.5.5--66ecf4f1d79aa8d8` |
| Host read removal | bowtie2 2.5.5, samtools 1.25 | `community.wave.seqera.io/library/bowtie2_samtools:f1b94ac6724d2844` |
| Taxonomic screening | kraken2 2.17.2 | `community.wave.seqera.io/library/kraken2:2.17.2--29bd42d1014ad0e4` |

### Host read removal

Reads are aligned to the host genome with bowtie2 (default settings), then `samtools fastq -f 13` keeps only pairs in which **both** mates are unmapped. A pair is removed as soon as one mate aligns to the host, which limits the amount of host (e.g. human) sequence passed downstream. CZ ID uses the same rule. The host index is either built from `--host_fasta` by the pipeline (in a `bw2_index/` folder; the prefix is the FASTA file name without extensions), or taken ready-made from `--host_index`, a folder containing the six `.bt2` files. If both are given, `--host_index` is used and no index is built. In both cases the index prefix is found at run time from the `*.rev.1.bt2` file, as in nf-core modules, so prefixes containing dots (e.g. `GRCh38.p14`) also work. The bowtie2 alignment summary of each sample is saved as `<sample>.bowtie2_host.log` and included in the MultiQC report (overall alignment rate to the host).

### Taxonomic screening (kraken2)

The host-free read pairs are classified with kraken2 (`--paired`) against a broad database given with `--kraken2_db` (a folder with the `hash.k2d`, `opts.k2d` and `taxo.k2d` files). A broad database (bacteria, archaea, viruses, human, fungi, protozoa…) is used on purpose: with a viral-only database, reads from other organisms that share a few k-mers with a virus would be classified as viral.

kraken2 is a screening step. It is fast and sensitive, but it classifies reads from shared k-mers, so a taxon supported by only a few reads can be a false positive (for example a virus closely related to the one actually present). The confidence threshold is left at the kraken2 default (`--kraken2_confidence 0`) to keep sensitivity high; candidates will be confirmed by mapping in the next step.

Each sample gets a kraken2 report (`<sample>.kraken2.report.txt`: read counts per taxon), which is also summarised in MultiQC. The per-read classification file can be large, so it is only written with `--kraken2_save_output true`.

The database is not included in the container image: it is an input of the pipeline, so it can be updated or replaced without rebuilding the image.

### MultiQC report

`assets/multiqc_config.yaml` adds a short description of the steps at the top of the report, and names and orders the sections in pipeline order (1. fastp, 2. host read removal, 3. kraken2). Tools that MultiQC cannot detect from their output files (bowtie2, samtools, kraken2) report their versions through `*_mqc_versions.yml` files, read at run time from the container, so the "Software Versions" section lists every tool.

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
nextflow run main.nf -profile local --reads 'my_data/*_R{1,2}.fastq.gz' --host_fasta 'host/genome.fa.gz' --kraken2_db 'db/k2_pluspf_08gb/'
```

With a bowtie2 index that is already built (saves the indexing step, which is long for a full genome):

```bash
nextflow run main.nf -profile local --reads 'my_data/*_R{1,2}.fastq.gz' --host_index 'host/bowtie2_index/' --kraken2_db 'db/k2_pluspf_08gb/'
```

A profile is required. No container engine is enabled outside profiles, so a run without `-profile` fails with `fastp: command not found` (exit status 127). `--reads` and `--kraken2_db` are also required: without them (and without `-profile test`), the run stops with `Parameter '...' is required but no value was provided`. A host reference is required too: without `--host_fasta` or `--host_index`, the run stops with `No host reference: provide --host_fasta ... or --host_index ...`.

| Profile | Use |
|---------|-----|
| `local` | Run on the current machine (laptop or a single EC2 instance) with Docker |
| `test` | Set `--reads`, `--host_fasta` and `--kraken2_db` to the test data in `test_data/`. Combine it with an execution profile: `-profile local,test` |

| Option | Default | Description |
|--------|---------|-------------|
| `-profile` | | Execution profile(s), comma-separated (see above) |
| `--reads` | none (required) | Glob pattern for paired-end FASTQ files |
| `--host_fasta` | none | Host genome FASTA (plain or gzipped), indexed with bowtie2-build. Required unless `--host_index` is given |
| `--host_index` | none | Folder with an existing bowtie2 index (`*.bt2` files). Takes precedence over `--host_fasta` |
| `--kraken2_db` | none (required) | Folder with a kraken2 database (`*.k2d` files) |
| `--kraken2_confidence` | `0` | kraken2 confidence threshold (0 to 1). Higher values reduce false positives but lower sensitivity |
| `--kraken2_save_output` | `false` | Also save the per-read kraken2 classification (`<sample>.kraken2.classified.txt`; large file) |
| `--multiqc_config` | `assets/multiqc_config.yaml` | MultiQC configuration (section names and order, report comment) |
| `-o` | `results` | Output directory (Nextflow option, single dash) |
| `-resume` | | Reuse cached results from a previous run |

Example:

```bash
nextflow run main.nf -profile local --reads 'my_data/*_R{1,2}.fastq.gz' --host_fasta 'host/genome.fa.gz' --kraken2_db 'db/k2_pluspf_08gb/' -o my_results -resume
```

Quote the glob pattern so that the shell does not expand it.

### Resources

CPUs are set per process label in `nextflow.config`, following the nf-core naming:

| Label | CPUs | Processes |
|-------|------|-----------|
| `process_single` | 1 | MultiQC |
| `process_medium` | 4 | fastp, bowtie2-build, bowtie2 + samtools, kraken2 |

With the `local` profile, `process.resourceLimits` caps every request at the number of CPUs of the machine running Nextflow (`Runtime.runtime.availableProcessors()`). On a 2-CPU laptop, a `process_medium` task therefore runs with 2 CPUs instead of failing. Without this cap, the local executor rejects a task that asks for more CPUs than the machine has.

kraken2 loads its whole database into memory: about 8 GB per task with an 8 GB database. Tasks run in parallel (one per sample), so check that the machine has enough RAM; memory limits per task are not set yet.

With the `local` profile, containers run with the host user ID (`docker.runOptions = '-u $(id -u):$(id -g)'`), so files in `work/` are owned by you, not by `root`.

## Outputs

```
results/
├── fastp/
│   ├── <sample>_filtered_R{1,2}.fastq.gz      # filtered reads (symlinks to work/)
│   └── <sample>_qc_report.{html,json}         # fastp reports
├── bowtie2/
│   ├── <sample>_host_removed_R{1,2}.fastq.gz  # host-free reads
│   └── <sample>.bowtie2_host.log              # bowtie2 alignment summary (host)
├── kraken2/
│   ├── <sample>.kraken2.report.txt            # read counts per taxon
│   └── <sample>.kraken2.classified.txt        # per-read classification (only with --kraken2_save_output true)
└── multiqc/
    ├── multiqc_report.html                    # fastp + bowtie2 + kraken2, all samples
    └── multiqc_data/
```

Results are organised by tool, as in nf-core pipelines. Outputs are published with workflow outputs (`publish:` and `output {}`). Everything is copied, except the intermediate fastp reads in `fastp/`, which are published as symlinks to `work/` to save disk space. These links break if `work/` is deleted.

## Test data

The pipeline is tested on small Illumina paired-end amplicon datasets (`sample1`, `sample2`) from the nf-core/viralrecon test set, hosted in the [nf-core/test-datasets](https://github.com/nf-core/test-datasets/tree/viralrecon) repository (`viralrecon` branch, `illumina/amplicon`). The files are not stored in this repository. Please refer to nf-core/test-datasets for their licence terms.

Download them into `test_data/`, which the `test` profile reads from:

    mkdir -p test_data && cd test_data
    B=https://raw.githubusercontent.com/nf-core/test-datasets/viralrecon/illumina/amplicon
    wget $B/sample1_R1.fastq.gz $B/sample1_R2.fastq.gz \
         $B/sample2_R1.fastq.gz $B/sample2_R2.fastq.gz

The test host genome is human chromosome 22 (GRCh38, UCSC hg38), as in the nf-core/viralrecon test configuration. The origin of the test reads is not documented, so a human host is assumed:

    wget https://hgdownload.soe.ucsc.edu/goldenPath/hg38/chromosomes/chr22.fa.gz

The test reads turn out to be SARS-CoV-2 amplicons (about 80 % of the pairs of `sample1` are classified as SARS-CoV-2 by kraken2).

The kraken2 database used for testing is PlusPFP-8 (October 2026 release, 5.1 GB download, 7.5 GB once extracted) from the [Kraken 2 index zone](https://benlangmead.github.io/aws-indexes/k2). Download it into `test_data/k2_pluspfp_08gb/`:

    mkdir -p test_data/k2_pluspfp_08gb && cd test_data/k2_pluspfp_08gb
    wget https://genome-idx.s3.amazonaws.com/kraken/k2_pluspfp_08_GB_20261022.tar.gz
    tar -xzf k2_pluspfp_08_GB_20261022.tar.gz && rm k2_pluspfp_08_GB_20261022.tar.gz

These datasets are only meant to check that the workflow runs end to end. They are not suitable for evaluating detection performance.

## Roadmap

- [x] Read QC with fastp and MultiQC
- [x] Host read removal (bowtie2 + samtools)
- [x] Taxonomic screening with kraken2
- [ ] Mapping to viral genomes with minimap2
- [ ] Custom Docker image for one step
- [ ] Execution on AWS (S3, AWS Batch), with recorded runtime and cost
