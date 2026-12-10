#!/usr/bin/env nextflow

include { fastpQC } from './modules/fastp.nf'
include { multiQC } from './modules/multiqc.nf'
include { bowtie2Build } from './modules/bowtie2_build.nf'
include { bowtie2Align } from './modules/bowtie2_align.nf'

params {
    reads: String
    host_fasta: Path?
    host_index: Path?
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
    qc_files_ch = fastpQC.out.json_report
        .mix(bowtie2Align.out.log)
        .mix(bowtie2Align.out.versions)
        .collect()
    multiQC(qc_files_ch, params.multiqc_config)

    publish:
    fq_cleaned = fastpQC.out.outfiles
    html_report = fastpQC.out.html_report
    json_report = fastpQC.out.json_report
    bw2_host_log = bowtie2Align.out.log
    multiqc_files = multiQC.out
    fq_host_removed = bowtie2Align.out.outfiles

}

output {
    fq_cleaned {
        path "cleaned_fq"
        mode "symlink"
    }
    html_report {
        path "reports"
    }
    json_report {
        path "reports"
    }
    bw2_host_log {
        path "reports"
    }
    multiqc_files {
        path "reports"
    }
    fq_host_removed {
        path "host_removed_fq"
    }
}