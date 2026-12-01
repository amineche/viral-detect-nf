#!/usr/bin/env nextflow

include { fastpQC } from './modules/fastp.nf'
include { multiQC } from './modules/multiqc.nf'

params {
    reads: String
}

workflow {

    main:
    fastq_ch = channel.fromFilePairs(params.reads)
        .view()
    fastpQC(fastq_ch)
    json_ch = fastpQC.out.json_report
        .collect()
        .view()
    multiQC(json_ch)

    publish:
    fq_filtered_outputs = fastpQC.out.outfiles
    html_report = fastpQC.out.html_report
    json_report = fastpQC.out.json_report
    html_multiqc = multiQC.out.html_multiqc_report
    multiqc_data = multiQC.out.multiqc_data
}

output {
    fq_filtered_outputs {
        path "cleaned_fq"
    }
    html_report {
        path "reports"
    }
    json_report {
        path "reports"
    }
    html_multiqc {
        path "reports/multiqc"
    }
    multiqc_data {
        path "reports/multiqc"
    }
}