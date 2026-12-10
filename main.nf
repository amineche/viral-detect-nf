#!/usr/bin/env nextflow

include { fastpQC } from './modules/fastp.nf'
include { multiQC } from './modules/multiqc.nf'
include { bowtie2Build } from './modules/bowtie2_build.nf'
include { bowtie2Align } from './modules/bowtie2_align.nf'
include { kraken2Classify } from './modules/kraken2.nf'

params {
    reads: String
    host_fasta: Path?
    host_index: Path?
    kraken2_db: Path
    kraken2_confidence: Float
    kraken2_save_output: Boolean
    multiqc_config: Path
}

workflow {

    main:
    fastq_ch = channel.fromFilePairs(params.reads)
        .view()
    fastpQC(fastq_ch)
    filtered_fastq_ch = fastpQC.out.outfiles
    if ( params.host_index ) {
        index_folder_ch = channel.value(params.host_index)
    } else if ( params.host_fasta ) {
        bowtie2Build(params.host_fasta)
        index_folder_ch = bowtie2Build.out.index_folder
    } else {
        error "No host reference: provide --host_fasta (FASTA, index built by the pipeline) or --host_index (folder with an existing bowtie2 index)."
    }
    bowtie2Align(filtered_fastq_ch, index_folder_ch)
    kraken2Classify(bowtie2Align.out.outfiles,
                    channel.value(params.kraken2_db),
                    channel.value(params.kraken2_confidence),
                    channel.value(params.kraken2_save_output)
                    )
    qc_files_ch = fastpQC.out.json_report
        .mix(bowtie2Align.out.log)
        .mix(bowtie2Align.out.versions)
        .mix(kraken2Classify.out.report.map {_sample_id, report -> report})
        .mix(kraken2Classify.out.versions)
        .collect()
    multiQC(qc_files_ch, params.multiqc_config)


    publish:
    fq_cleaned = fastpQC.out.outfiles
    html_report = fastpQC.out.html_report
    json_report = fastpQC.out.json_report
    bw2_host_log = bowtie2Align.out.log
    multiqc_files = multiQC.out
    fq_host_removed = bowtie2Align.out.outfiles
    kraken2_report = kraken2Classify.out.report
    kraken2_classified = kraken2Classify.out.classified
}

output {
    fq_cleaned {
        path "fastp"
        mode "symlink"
    }
    html_report {
        path "fastp"
    }
    json_report {
        path "fastp"
    }
    bw2_host_log {
        path "bowtie2"
    }
    fq_host_removed {
        path "bowtie2"
    }
    kraken2_report {
        path "kraken2"
    }
    kraken2_classified {
        path "kraken2"
    }
    multiqc_files {
        path "multiqc"
    }
}